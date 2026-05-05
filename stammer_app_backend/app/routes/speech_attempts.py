import os
import json
import re
import tempfile
import logging
from datetime import datetime
from fastapi import APIRouter, UploadFile, File, Form, HTTPException, Depends
from sqlalchemy.orm import Session
from openai import OpenAI
from app.database import get_db
from app.models import SpeechAttempt
from app.utils.hints import get_fault_rank, get_hint_by_type, get_rhythm_hint


try:
    from pydub import AudioSegment, silence as pydub_silence
    from pydub.utils import which
    PYDUB_AVAILABLE = True

    # Explicit ffmpeg path on Windows
    FFMPEG_PATH = r"C:\ffmpeg\ffmpeg-8.0.1-essentials_build\bin\ffmpeg.exe"
    AudioSegment.converter = FFMPEG_PATH

except Exception as e:
    PYDUB_AVAILABLE = False
    print("Failed to init pydub:", e)


try:
    import soundfile as sf
    SNDFILE_AVAILABLE = True
except Exception:
    SNDFILE_AVAILABLE = False

# -------------------------
# Logging setup
# -------------------------
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

router = APIRouter()

# -------------------------
# OpenAI setup
# -------------------------
client = OpenAI(api_key=os.getenv("OPENAI_API_KEY"))

# -------------------------
# Scoring formula (Alya's version)
# -------------------------
def calculate_sentence_score(B, R, P, F, T):
    Wb, Wr, Wp, Wf = 10, 8, 6, 3
    base_score = 100
    penalty = (B * Wb) + (R * Wr) + (P * Wp) + (F * Wf)
    length_factor = 8 / T if T > 0 else 1
    adjusted_penalty = penalty * length_factor
    score = max(0, base_score - adjusted_penalty)
    return round(score, 1)

# -------------------------
# Helpers: safe access + build transcript
# -------------------------
def _safe_get(obj, key, default=None):
    if obj is None:
        return default
    if isinstance(obj, dict):
        return obj.get(key, default)
    return getattr(obj, key, default)

def build_word_timing_from_transcript(transcript):
    words = []
    segments = _safe_get(transcript, "segments", []) or []

    # existing behavior if segments with words are present
    for seg in segments:
        seg_words = _safe_get(seg, "words", None)
        if seg_words:
            for w in seg_words:
                word_text = _safe_get(w, "word", "").strip()
                start = float(_safe_get(w, "start", _safe_get(seg, "start", 0) or 0))
                end = float(_safe_get(w, "end", _safe_get(seg, "end", start) or start))
                words.append({"word": word_text, "start": round(start, 2), "end": round(end, 2)})
        else:
            seg_text = _safe_get(seg, "text", "") or ""
            toks = seg_text.strip().split()
            if not toks:
                continue
            seg_start = float(_safe_get(seg, "start", 0) or 0)
            seg_end = float(_safe_get(seg, "end", seg_start) or seg_start)
            duration = max(0.0001, seg_end - seg_start)
            per_word = duration / len(toks)
            for i, w in enumerate(toks):
                words.append({
                    "word": w,
                    "start": round(seg_start + i * per_word, 2),
                    "end": round(seg_start + (i + 1) * per_word, 2),
                })

    # --- Fallback: if no words were parsed, try using top-level transcript text
    if not words:
        top_text = _safe_get(transcript, "text", "") or ""
        if top_text.strip():
            # try to estimate duration from segments last end, or default 2s
            segments = _safe_get(transcript, "segments", [])
            total_end = 0.0
            try:
                if segments:
                    total_end = float(_safe_get(segments[-1], "end", 0) or 0)
            except Exception:
                total_end = 0.0
            # If we don't have a duration, just spread across 2 seconds to allow detectors to use timings
            total_end = total_end or max(2.0, len(top_text.split()) * 0.3)
            toks = top_text.strip().split()
            per_word = total_end / max(1, len(toks))
            for i, w in enumerate(toks):
                words.append({
                    "word": w,
                    "start": round(i * per_word, 2),
                    "end": round((i + 1) * per_word, 2),
                })
    return words


# -------------------------
# Deterministic transcript detectors
# -------------------------
def detect_blocks_by_timing(word_transcript, silence_threshold=1.2):
    if not word_transcript:
        return 0
    blocks = 0
    wt = sorted(word_transcript, key=lambda x: x["start"])
    for a, b in zip(wt, wt[1:]):
        gap = (b["start"] or 0) - (a["end"] or 0)
        if gap >= silence_threshold:
            blocks += 1
    return blocks

def _is_single_letter_token(tok):
    if tok is None:
        return False
    tok = tok.strip()
    return len(tok) == 1

def detect_repetitions(text=None, word_transcript=None, short_dur=0.35, max_gap=0.45):
    """
    Detect repetitions using both text and timing, with a small Arabic-specific tweak:
    - short tokens like 'مم', 'بب', 'لل' (after removing diacritics) are counted as stutter.
    """
    if not text and not word_transcript:
        return 0

    reps = 0
    text_lc = (text or "").lower()

    # 1) hyphen / tatweel-like patterns (existing logic)
    hyphen_pattern = re.findall(
        r'(?:[^\s\-\u0640]+(?:[-\u0640][^\s\-\u0640]+)+)',
        text_lc,
        flags=re.UNICODE
    )
    for token in hyphen_pattern:
        parts = re.split(r'[-\u0640]', token)
        if len(parts) >= 2:
            reps += 1

    # 2) exact consecutive word repetitions
    word_rep = re.findall(
        r'(?:(?<=\s)|^)(\S+)\s+\1(?=(\s|$))',
        text_lc,
        flags=re.UNICODE
    )
    reps += len(word_rep)

    # 3) tokens split + Arabic-specific short repeated-letter tokens
    normalized = re.sub(r'[.,;،؟!]', ' ', text_lc)
    tokens = normalized.split()

    def strip_arabic_diacritics(s: str) -> str:
        # Arabic diacritics: 064B–0652 + 0670
        return re.sub(r'[\u064B-\u0652\u0670]', '', s)

    has_arabic = any('\u0600' <= ch <= '\u06FF' for ch in text_lc)
    if has_arabic:
        for tok in tokens:
            base = strip_arabic_diacritics(tok)
            # short tokens like "مم", "بب", "لل"
            if 1 < len(base) <= 3:
                if re.search(r'([\u0621-\u064A])\1', base):
                    reps += 1

    # 4) single-letter token runs (existing logic)
    i = 0
    while i < len(tokens):
        if _is_single_letter_token(tokens[i]):
            run_char = tokens[i]
            run_len = 1
            j = i + 1
            while j < len(tokens) and _is_single_letter_token(tokens[j]) and tokens[j] == run_char:
                run_len += 1
                j += 1
            if run_len >= 2:
                reps += 1
            else:
                followed_by = tokens[j] if j < len(tokens) else None
                if run_len == 1 and followed_by and followed_by.startswith(run_char):
                    reps += 1
            i = j
        else:
            i += 1

    # 5) timing-based logic using word_transcript (existing logic)
    if word_transcript:
        wt = sorted(word_transcript, key=lambda x: x["start"])
        j = 0
        while j < len(wt) - 1:
            a = wt[j]
            b = wt[j + 1]
            a_word = (a["word"] or "").strip().lower()
            b_word = (b["word"] or "").strip().lower()
            a_dur = max(0.0, float(a.get("end", 0)) - float(a.get("start", 0)))
            b_dur = max(0.0, float(b.get("end", 0)) - float(b.get("start", 0)))
            gap = (b.get("start", 0) or 0) - (a.get("end", 0) or 0)

            # same word twice, short, and close
            if (
                a_word and b_word and a_word == b_word and
                a_dur <= short_dur and b_dur <= short_dur and
                gap <= max_gap
            ):
                reps += 1
                j += 2
                continue

            # single-letter runs leading into a word
            if _is_single_letter_token(a_word) and _is_single_letter_token(b_word):
                k = j + 2
                while k < len(wt) and _is_single_letter_token((wt[k]["word"] or "").strip().lower()):
                    k += 1
                if k < len(wt):
                    next_word = (wt[k]["word"] or "").strip().lower()
                    if next_word and next_word.startswith(a_word) and (float(wt[k]["start"]) - float(a.get("end", 0))) <= 1.0:
                        reps += 1
                        j = k + 1
                        continue

            # two short words followed by a word starting with same char
            if a_word and b_word and len(a_word) <= 2 and len(b_word) <= 2 and gap <= max_gap:
                if j + 2 < len(wt):
                    next_word = (wt[j + 2]["word"] or "").strip().lower()
                    if next_word and next_word.startswith(a_word):
                        reps += 1
                        j += 3
                        continue

            j += 1

    return reps

def detect_prolongations(text, word_transcript=None, char_repeat_threshold=3):
    if not text and not word_transcript:
        return 0
    p = 0
    text_lc = (text or "").lower()
    long_chars = re.findall(r'(.)\1{' + str(char_repeat_threshold - 1) + r',}', text_lc)
    p += len(long_chars)
    hyphen_tokens = re.findall(r'\b(?:[^\s-]+(?:-[^\s-]+)+)\b', text_lc)
    for token in hyphen_tokens:
        parts = token.split("-")
        single_letter_parts = sum(1 for part in parts if len(part) == 1)
        if single_letter_parts >= 3:
            p += 1
    if word_transcript:
        for w in word_transcript:
            try:
                dur = float(w["end"]) - float(w["start"])
            except Exception:
                dur = 0
            if dur >= 0.8 and re.search(r'(.)\1{2,}', w["word"] or ""):
                p += 1
    return p

def detect_fillers(text, extra_fillers=None):
    if not text:
        return 0
    base = [r'\buh\b', r'\bum\b', r'\bah\b', r'\ber\b', r'\bmm\b', r'\bhmm\b', r'\byou know\b', r'\bi mean\b']
    arabic = [r'يعني', r'مم+', r'يع', r'آ{1,}', r'اه+', r'آه']
    patt = base + arabic
    if extra_fillers:
        patt += extra_fillers
    text_lc = text.lower()
    count = 0
    for p in patt:
        found = re.findall(p, text_lc, flags=re.IGNORECASE | re.UNICODE)
        count += len(found)
    return count


# -------------------------
# Audio-level detector (energy/onset-based)
# -------------------------
def _ffmpeg_convert(src, dst):
    """Try to use ffmpeg to convert to 16k mono wav; returns True on success."""
    import subprocess

    # use the same path we set for pydub
    ffmpeg_bin = r"C:\ffmpeg\ffmpeg-8.0.1-essentials_build\bin\ffmpeg.exe"

    try:
        cmd = [ffmpeg_bin, "-y", "-i", src, "-ar", "16000", "-ac", "1", dst]
        subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return True
    except Exception as e:
        logger.debug("ffmpeg conversion failed: %s", e)
        return False


def analyze_audio_for_reps_blocks(file_path, onset_thresh=0.18, sil_thresh=0.06, rep_gap=0.45):
    """
    Tunable audio-level detector.
    """
    res = {
        "repetitions": 0,
        "blocks": 0,
        "prolongations": 0,
        "onset_times": [],
        "silence_times": [],
        "rep_clusters": [],
        "short_rep_pairs": [],
        "notes": []
    }
    tmp_wav = None
    try:
        # 1) convert file to 16k mono wav (temp)
        tmp_wav = tempfile.NamedTemporaryFile(delete=False, suffix=".wav")
        tmp_wav.close()
        wav_path = tmp_wav.name
        converted = False

        if PYDUB_AVAILABLE:
            try:
                audio = AudioSegment.from_file(file_path)
                audio = audio.set_frame_rate(16000).set_channels(1)
                audio.export(wav_path, format="wav")
                res["notes"].append("Converted via pydub")
                converted = True
            except Exception as e:
                res["notes"].append(f"pydub convert failed: {e}")

        if not converted:
            ok = _ffmpeg_convert(file_path, wav_path)
            if ok:
                res["notes"].append("Converted via ffmpeg")
                converted = True

        if not converted:
            res["notes"].append("No conversion available; skipping audio-level analysis")
            return res

        # 2) read wav samples
        sr = 16000
        y = None
        if SNDFILE_AVAILABLE:
            y, sr = sf.read(wav_path)
            if y.ndim > 1:
                y = y.mean(axis=1)
            res["notes"].append(f"Loaded WAV with soundfile sr={sr}, samples={len(y)}")
        else:
            try:
                from scipy.io import wavfile
                sr, y = wavfile.read(wav_path)
                # convert integers to float32 in [-1,1]
                if hasattr(y, "dtype") and y.dtype.kind == 'i':
                    maxv = float(2 ** (8 * y.dtype.itemsize - 1))
                    y = y.astype('float32') / maxv
                if y.ndim > 1:
                    y = y.mean(axis=1)
                res["notes"].append(f"Loaded WAV with scipy sr={sr}, samples={len(y)}")
            except Exception as e:
                res["notes"].append(f"Failed to read WAV: {e}")
                return res

        import numpy as np

        # 3) framing + short-time energy
        frame_ms = 25
        hop_ms = 10
        frame_len = int(sr * frame_ms / 1000)
        hop_len = int(sr * hop_ms / 1000)
        if frame_len <= 0 or hop_len <= 0:
            res["notes"].append("Invalid frame/hop lengths computed; aborting")
            return res

        pad = (frame_len - (len(y) % hop_len)) % hop_len
        if pad > 0:
            y = np.concatenate([y, np.zeros(pad)])

        frames = []
        energies = []
        for i in range(0, len(y) - frame_len + 1, hop_len):
            frame = y[i:i + frame_len]
            energies.append(float(np.sum(frame ** 2)))
            frames.append((i, i + frame_len))
        energies = np.array(energies)

        # smoothing window (approx 100ms)
        window = max(1, int(0.1 / (hop_ms / 1000)))
        energies_smooth = np.convolve(energies, np.ones(window) / window, mode='same')

        # safe normalization to [0,1]
        emin = float(np.min(energies_smooth)) if energies_smooth.size else 0.0
        emax = float(np.max(energies_smooth)) if energies_smooth.size else 0.0
        denom = (emax - emin) if (emax - emin) > 1e-12 else 1e-12
        en_norm = (energies_smooth - emin) / denom

        # 4) onset detection (local peaks above onset_thresh)
        onsets_idx = []
        for i in range(1, len(en_norm) - 1):
            if en_norm[i] > onset_thresh and en_norm[i] > en_norm[i - 1] and en_norm[i] >= en_norm[i + 1]:
                onsets_idx.append(i)
        onset_times = [round((frames[i][0]) / float(sr), 3) for i in onsets_idx]
        res["onset_times"] = onset_times

        # 5) silence detection via sil_thresh
        sil_frames = en_norm < sil_thresh
        sil_regions = []
        in_sil = False
        start_idx = None
        for idx, val in enumerate(sil_frames):
            if val and not in_sil:
                in_sil = True
                start_idx = idx
            elif not val and in_sil:
                end_idx = idx - 1
                in_sil = False
                sil_regions.append((start_idx, end_idx))
        if in_sil and start_idx is not None:
            sil_regions.append((start_idx, len(sil_frames) - 1))

        # translate frame indices to times (only keep silences >= min_sil_dur)
        min_sil_dur = 0.9
        sil_times = []
        for s, e in sil_regions:
            t0 = frames[s][0] / float(sr)
            t1 = frames[e][1] / float(sr)
            if (t1 - t0) >= min_sil_dur:
                sil_times.append((round(t0, 3), round(t1, 3)))
        res["silence_times"] = sil_times
        res["blocks"] = len(sil_times)

        # 6) repetition clusters from onset_times using rep_gap (seconds)
        rep_candidates = []
        if onset_times:
            cluster = [onset_times[0]]
            for t in onset_times[1:]:
                if t - cluster[-1] <= rep_gap:
                    cluster.append(t)
                else:
                    if len(cluster) >= 2:
                        rep_candidates.append(cluster)
                    cluster = [t]
            if len(cluster) >= 2:
                rep_candidates.append(cluster)
        res["rep_clusters"] = rep_candidates

        # 7) short adjacent speech region detection (energy mask -> speech regions)
        speech_mask = en_norm > max(0.12, sil_thresh * 1.5)  # ensure speech threshold is above silence
        speech_regions = []
        in_s = False
        s0 = None
        for idx, val in enumerate(speech_mask):
            if val and not in_s:
                in_s = True
                s0 = idx
            elif not val and in_s:
                s1 = idx - 1
                in_s = False
                speech_regions.append((s0, s1))
        if in_s:
            speech_regions.append((s0, len(speech_mask) - 1))

        # convert speech regions to time ranges and durations
        speech_times = []
        for s, e in speech_regions:
            t0 = frames[s][0] / float(sr)
            t1 = frames[e][1] / float(sr)
            dur = max(0.0, t1 - t0)
            speech_times.append((round(t0, 3), round(t1, 3), round(dur, 3)))

        # detect short adjacent pairs (use rep_gap for gap threshold)
        short_reps = []
        for i in range(len(speech_times) - 1):
            dur_i = speech_times[i][2]
            dur_j = speech_times[i + 1][2]
            gap = speech_times[i + 1][0] - speech_times[i][1]
            if dur_i <= 0.45 and dur_j <= 0.45 and gap <= rep_gap:
                short_reps.append((speech_times[i], speech_times[i + 1]))
        res["short_rep_pairs"] = short_reps

        # 8) compute repetitions: combine rep_candidates and short_reps
        res["repetitions"] = max(0, int(len(rep_candidates) + len(short_reps)))

        # 9) prolongations: long speech regions >= 0.8s
        prolongs = [(t0, t1) for (t0, t1, dur) in speech_times if dur >= 0.8]
        res["prolongations"] = int(len(prolongs))

        # final safety assignments
        res["blocks"] = len(sil_times)
        res["repetitions"] = max(0, int(res.get("repetitions", 0)))
        res["prolongations"] = int(res.get("prolongations", 0))

        return res

    except Exception as e:
        logger.exception("audio analysis failed")
        res["notes"].append(f"audio analysis exception: {e}")
        return res

    finally:
        try:
            if tmp_wav is not None:
                os.unlink(tmp_wav.name)
        except Exception:
            pass


# -------------------------
# Merge helper: transcript + audio
# -------------------------
def merge_disfluencies(blocks_t, reps_t, prolong_t, fillers_t, audio_analysis):
    blocks_a = int(audio_analysis.get("blocks", 0) or 0)
    reps_a = int(audio_analysis.get("repetitions", 0) or 0)
    prolong_a = int(audio_analysis.get("prolongations", 0) or 0)

    # BLOCKS: allow one pause as normal
    if blocks_t == 0 and blocks_a <= 1:
        B = 0
    else:
        B = max(blocks_t, blocks_a)

    # REPETITIONS: be much gentler when transcript sees nothing
    if reps_t == 0:
        if reps_a <= 5:
            # up to 5 "audio reps" = treat as normal rhythm
            R = 0
        elif reps_a <= 10:
            # mild suspicious pattern → at most 1 repetition
            R = 1
        else:
            # many audio reps → still downscale strongly
            R = max(2, reps_a // 4)
    else:
        # transcript saw real repetitions → trust higher of text/audio
        R = max(reps_t, reps_a)

    # PROLONGATIONS: allow one long region if text is clean
    if prolong_t == 0 and prolong_a <= 1:
        P = 0
    else:
        P = max(prolong_t, prolong_a)

    F = int(fillers_t or 0)
    return B, R, P, F



# -------------------------
# Main route
# -------------------------
@router.post("/analyze/")
async def analyze_speech(
    kid_id: int = Form(...),
    sentence_id: int = Form(...),
    expected_sentence: str = Form(...),
    file: UploadFile = File(...),
    db: Session = Depends(get_db)
):
    temp_file_path = None
    try:
        # 1 - attempt number
        last_attempt = (
            db.query(SpeechAttempt)
            .filter(SpeechAttempt.kid_id == kid_id, SpeechAttempt.sentence_id == sentence_id)
            .order_by(SpeechAttempt.attempt_number.desc())
            .first()
        )
        attempt_number = 1 if not last_attempt else last_attempt.attempt_number + 1

        # 2 - save temp audio
        with tempfile.NamedTemporaryFile(delete=False, suffix=".wav") as tmp:
            temp_file_path = tmp.name
            tmp.write(await file.read())
        logger.info("Saved temp audio: %s", temp_file_path)

        # defensive defaults
        word_transcript = []
        spoken_sentence = ""
        total_voice_duration = 0.0
        detected_language = "unknown"

        # 3 - whisper transcription (keep disfluencies)
        with open(temp_file_path, "rb") as audio_file:
            transcript = client.audio.transcriptions.create(
                model="whisper-1",
                file=audio_file,
                response_format="verbose_json",
                temperature=0.0,
                prompt=(
                    "Keep all disfluencies exactly as spoken — include repetitions "
                    "like 'c-c-can', prolongations like 'ssssso', fillers like 'uh', "
                    "'um', 'ah', and pauses. Do not clean or normalize text."
                )
            )

        detected_language = getattr(transcript, "language", "unknown") or "unknown"
        try:
            segments = _safe_get(transcript, "segments", [])
            total_voice_duration = float(_safe_get(segments[-1], "end", 0)) if segments else 0.0
        except Exception:
            total_voice_duration = 0.0

        # 4 - transcript word timings + spoken sentence
        word_transcript = build_word_timing_from_transcript(transcript) or []
        if word_transcript:
            spoken_sentence = " ".join([w["word"] for w in word_transcript]).strip()
        else:
            top_text = _safe_get(transcript, "text", "") or ""
            if top_text.strip():
                spoken_sentence = top_text.strip()
                logger.info("FALLBACK: using top-level transcript.text as spoken_sentence")
                toks = spoken_sentence.split()
                estimated_duration = 0.0
                try:
                    segments = _safe_get(transcript, "segments", []) or []
                    if segments:
                        estimated_duration = float(_safe_get(segments[-1], "end", 0) or 0)
                except Exception:
                    estimated_duration = 0.0
                estimated_duration = estimated_duration or max(2.0, len(toks) * 0.3)
                per_word = estimated_duration / max(1, len(toks))
                word_transcript = []
                for i, w in enumerate(toks):
                    word_transcript.append({
                        "word": w,
                        "start": round(i * per_word, 2),
                        "end": round((i + 1) * per_word, 2),
                    })
            else:
                spoken_sentence = ""

        logger.info("DETECTED_LANGUAGE: %s", detected_language)
        logger.debug("RAW_TRANSCRIPT_TEXT: %s", _safe_get(transcript, "text", None))
        logger.info("SPOKEN_SENTENCE: %s", spoken_sentence)
        logger.debug("WORD_TRANSCRIPT sample: %s", word_transcript[:80])

        # 5 - deterministic transcript detectors
        blocks_by_timing = detect_blocks_by_timing(word_transcript, silence_threshold=1.2)
        reps_by_transcript = detect_repetitions(text=spoken_sentence, word_transcript=word_transcript)
        prolong_by_transcript = detect_prolongations(spoken_sentence, word_transcript=word_transcript, char_repeat_threshold=3)
        fillers_by_transcript = detect_fillers(spoken_sentence)

        # 6 - audio-level analysis (language-aware sensitivity)
        lang_short = (str(detected_language) or "unknown").lower()
        is_ar = lang_short.startswith("ar")

        if is_ar:
            audio_analysis = analyze_audio_for_reps_blocks(
                temp_file_path,
                onset_thresh=0.12,   # more sensitive for Arabic
                sil_thresh=0.04,     # detect quieter blocks
                rep_gap=0.60         # allow closer repetitions
            )
        else:
            audio_analysis = analyze_audio_for_reps_blocks(
                temp_file_path,
                onset_thresh=0.25,  # was 0.18 → require stronger peaks
                sil_thresh=0.08,    # was 0.06 → less "fake silence"
                rep_gap=0.35        # was 0.45 → clusters must be closer to count
            )

        blocks_audio = int(audio_analysis.get("blocks", 0) or 0)
        reps_audio = int(audio_analysis.get("repetitions", 0) or 0)
        prolong_audio = int(audio_analysis.get("prolongations", 0) or 0)

        logger.info(f"[AUDIO] B={blocks_audio} R={reps_audio} P={prolong_audio} Notes={audio_analysis.get('notes')}")

        # 6.5 - merge transcript + audio in a gentle way
        B, R, P, F = merge_disfluencies(
            blocks_by_timing,
            reps_by_transcript,
            prolong_by_transcript,
            fillers_by_transcript,
            audio_analysis
        )

        # 7 - score and save
        T = max(1.0, float(total_voice_duration or 0.0))  # use seconds of speech as length factor
        score = calculate_sentence_score(B, R, P, F, T)

        new_attempt = SpeechAttempt(
            kid_id=kid_id,
            sentence_id=sentence_id,
            attempt_number=attempt_number,
            audio_file=file.filename,
            blocks=B,
            repetitions=R,
            prolongations=P,
            filler_words=F,
            score=score,
            created_at=datetime.utcnow(),
        )
        db.add(new_attempt)
        db.commit()
        db.refresh(new_attempt)

        # 8 - select hint (same as before)
        lang = str(detected_language).lower() if detected_language else "unknown"
        language_code = "en"
        if lang.startswith("en"):
            language_code = "en"
        elif lang.startswith("ar") or lang in ("arabic", "ar", "arabic-"):
            language_code = "ar"

        fault_order = get_fault_rank(B, R, P, F)
        hint_obj = None
        if attempt_number == 1:
            if fault_order:
                hint_obj = get_hint_by_type(db, fault_order[0], language_code)
        elif attempt_number == 2:
            if len(fault_order) >= 2:
                hint_obj = get_hint_by_type(db, fault_order[1], language_code)
            elif fault_order:
                hint_obj = get_hint_by_type(db, fault_order[0], language_code)
        else:
            hint_obj = get_rhythm_hint(db, language_code)

        hint_data = None
        if hint_obj:
            hint_data = {
                "id": hint_obj.id,
                "hint_type": hint_obj.hint_type,
                "hint_text": hint_obj.hint_text,
                "language_code": hint_obj.language_code,
                "audio_path": getattr(hint_obj, "audio_path", None),
            }

        # cleanup
        try:
            if temp_file_path and os.path.exists(temp_file_path):
                os.remove(temp_file_path)
        except Exception as ex:
            logger.warning("Failed to remove temp file: %s", ex)

        # return (include audio_analysis in debug)
        return {
            "message": "Speech analyzed and saved successfully",
            "kid_id": kid_id,
            "sentence_id": sentence_id,
            "attempt_number": attempt_number,
            "score": score,
            "disfluencies": {"blocks": B, "repetitions": R, "prolongations": P, "fillers": F},
            "spoken_sentence": spoken_sentence,
            "detected_language": detected_language,
            "attempt_id": new_attempt.id,
            "hint": hint_data,
            "debug": {
                "transcript_blocks": blocks_by_timing,
                "transcript_reps": reps_by_transcript,
                "audio_blocks": blocks_audio,
                "audio_reps": reps_audio,
                "audio_notes": audio_analysis.get("notes", []),
                "audio_rep_clusters": audio_analysis.get("rep_clusters"),
                "audio_short_rep_pairs": audio_analysis.get("short_rep_pairs"),
                "audio_silence_times": audio_analysis.get("silence_times"),
                "word_transcript_sample": word_transcript[:50],
            }
        }

    except Exception as e:
        logger.exception("Error during speech analysis")
        try:
            if temp_file_path and os.path.exists(temp_file_path):
                os.remove(temp_file_path)
        except Exception:
            pass
        raise HTTPException(status_code=500, detail=str(e))
