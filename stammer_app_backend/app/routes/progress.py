from ast import List
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from datetime import datetime
from app import models, schemas
from app.database import get_db
from app.utils.auth import get_current_user
from fastapi import Form
from datetime import timedelta
from sqlalchemy import func


router = APIRouter(prefix="/progress", tags=["Progress"])


# Replace your current update endpoint with this implementation
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Form
from sqlalchemy.orm import Session
from sqlalchemy import func
from datetime import datetime, timezone, timedelta
from app import models, schemas
from app.database import get_db
from app.utils.auth import get_current_user

router = APIRouter(prefix="/progress", tags=["Progress"])


@router.post("/update")
def update_story_progress(
    kid_id: int = Form(...),
    story_id: int = Form(...),
    current_sentence_id: int = Form(...),
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    # Validate kid & story
    kid = db.query(models.Kid).filter(models.Kid.id == kid_id).first()
    if not kid:
        raise HTTPException(status_code=404, detail="Kid not found")

    story = db.query(models.Story).filter(models.Story.id == story_id).first()
    if not story:
        raise HTTPException(status_code=404, detail="Story not found")

    # Get sentence and verify belonging
    sentence = db.query(models.StorySentence).filter(
        models.StorySentence.id == current_sentence_id
    ).first()
    if not sentence or sentence.story_id != story_id:
        raise HTTPException(status_code=404, detail="Sentence not found in story")

    # Ensure we compute total sentences from DB (not a possibly stale cached field)
    total_sentences = db.query(func.count(models.StorySentence.id)).filter(
        models.StorySentence.story_id == story_id
    ).scalar() or 0

    if total_sentences == 0:
        # nothing to compute; avoid division by zero
        progress_percentage = 0.0
        completed = False
    else:
        # If your order_index is 0-based (0..N-1), use +1. 
        # If your order_index is already 1-based, remove the +1.
        position = (sentence.order_index or 0) + 1
        raw_percent = (position / total_sentences) * 100.0
        # clamp to [0, 100] and round to 1 decimal place
        progress_percentage = round(max(0.0, min(100.0, raw_percent)), 1)
        completed = position >= total_sentences

    # Get or create KidStoryProgress
    progress = (
        db.query(models.KidStoryProgress)
        .filter(
            models.KidStoryProgress.kid_id == kid_id,
            models.KidStoryProgress.story_id == story_id
        )
        .first()
    )

    now = datetime.now(timezone.utc)

    if progress:
        # Only update if we advanced the furthest sentence index (prevents regressions)
        prev_index = 0
        if progress.current_sentence_id:
            prev_sentence = db.query(models.StorySentence).filter(
                models.StorySentence.id == progress.current_sentence_id
            ).first()
            prev_index = (prev_sentence.order_index or 0) + 1 if prev_sentence else 0

        if position > prev_index:
            progress.current_sentence_id = current_sentence_id
            progress.progress_percentage = progress_percentage
            progress.completed = completed
            progress.updated_at = now
        else:
            # Optionally update timestamp even if not advanced
            progress.updated_at = now
    else:
        progress = models.KidStoryProgress(
            kid_id=kid_id,
            story_id=story_id,
            current_sentence_id=current_sentence_id,
            progress_percentage=progress_percentage,
            completed=completed,
            created_at=now,
            updated_at=now,
        )
        db.add(progress)

    # Calculate average score using ONLY attempts that have score != NULL
    score_attempts = (
        db.query(models.SpeechAttempt.score)
        .join(models.StorySentence, models.SpeechAttempt.sentence_id == models.StorySentence.id)
        .filter(
            models.SpeechAttempt.kid_id == kid_id,
            models.StorySentence.story_id == story_id,
            models.SpeechAttempt.score != None
        )
        .all()
    )
    # score_attempts is list of tuples like [(score,), (score,), ...]
    scores = [s[0] for s in score_attempts if s and s[0] is not None]
    if scores:
        avg_score = round(sum(scores) / len(scores), 2)
        progress.score = avg_score
    else:
        progress.score = None

    db.commit()
    db.refresh(progress)

    return {
        "message": "Progress updated successfully",
        "story_id": story_id,
        "current_sentence_id": current_sentence_id,
        "progress_percentage": progress.progress_percentage,
        "completed": progress.completed,
        "score": progress.score,
    }




@router.get("/current")
def get_current_progress(
    kid_id: int,
    story_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    progress = (
        db.query(models.KidStoryProgress)
        .filter(
            models.KidStoryProgress.kid_id == kid_id,
            models.KidStoryProgress.story_id == story_id
        )
        .first()
    )
    if not progress:
        return {"current_sentence_id": None, "progress_percentage": 0.0}

    return {
        "current_sentence_id": progress.current_sentence_id,
        "progress_percentage": progress.progress_percentage,
    }



@router.get("/overview")
def get_kid_progress_overview(
    kid_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Returns a detailed progress overview for the Progress Page:
    - Current level & fluency
    - Average scores and disfluencies
    - Weekly improvements
    - Streak days
    - Story progress summaries
    """
    kid = db.query(models.Kid).filter(models.Kid.id == kid_id).first()
    if not kid:
        raise HTTPException(status_code=404, detail="Kid not found")

    # -------------------------------
    # 1️⃣ Story progress
    # -------------------------------
    story_progress_records = (
        db.query(models.KidStoryProgress, models.Story)
        .join(models.Story, models.KidStoryProgress.story_id == models.Story.id)
        .filter(models.KidStoryProgress.kid_id == kid_id)
        .all()
    )

    story_data = []
    for progress, story in story_progress_records:
        title = None
        if story.localizations:
            loc = next(
                (l for l in story.localizations if l.language_code == "en"), None
            )
            title = loc.title_localized if loc else f"Story {story.id}"
        else:
            title = f"Story {story.id}"

        story_data.append({
            "story_id": story.id,
            "title": title,
            "level": story.level,
            "progress": progress.progress_percentage,
            "completed": progress.completed,
            "score": progress.score,
        })

    # -------------------------------
    # 2️⃣ Attempts summary
    # -------------------------------
    attempts = db.query(models.SpeechAttempt).filter(
        models.SpeechAttempt.kid_id == kid_id
    ).all()

    total_attempts = len(attempts)
    avg_score = (
        round(sum(a.score for a in attempts if a.score) / total_attempts, 2)
        if total_attempts > 0
        else 0.0
    )

    # -------------------------------
    # 3️⃣ Weekly performance change
    # -------------------------------
    from datetime import timezone

    now = datetime.now(timezone.utc)
    this_week_start = now - timedelta(days=7)
    prev_week_start = now - timedelta(days=14)


    this_week = [a for a in attempts if a.created_at and a.created_at >= this_week_start]
    last_week = [
        a for a in attempts
        if a.created_at and prev_week_start <= a.created_at < this_week_start
    ]

    def avg_metric(attempts, field):
        vals = [getattr(a, field) or 0 for a in attempts]
        return sum(vals) / len(vals) if vals else 0

    fluency_change = avg_metric(this_week, "score") - avg_metric(last_week, "score")
    blocks_change = avg_metric(last_week, "blocks") - avg_metric(this_week, "blocks")
    repetitions_change = avg_metric(last_week, "repetitions") - avg_metric(this_week, "repetitions")

    # -------------------------------
    # 4️⃣ Streak calculation
    # -------------------------------
    days_with_attempts = sorted(
        {a.created_at.date() for a in attempts if a.created_at}
    )
    streak = 0
    today = datetime.utcnow().date()
    for i in range(len(days_with_attempts)):
        if today - timedelta(days=i) in days_with_attempts:
            streak += 1
        else:
            break

    # -------------------------------
    # 5️⃣ Response
    # -------------------------------
    return {
        "kid_name": f"{kid.first_name} {kid.last_name}",
        "level": kid.level,
        "average_score": avg_score,
        "weekly_metrics": {
            "fluency_change": round(fluency_change, 1),
            "blocks_change": round(blocks_change, 1),
            "repetitions_change": round(repetitions_change, 1),
        },
        "streak_days": streak,
        "total_attempts": total_attempts,
        "stories": story_data,
    }










