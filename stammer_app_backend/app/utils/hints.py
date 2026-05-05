# app//utils.py
from typing import List, Optional
from sqlalchemy.orm import Session
from app.models import Hint

KEY_MAP = {
    "blocks": "block",
    "repetitions": "repetition",
    "prolongations": "prolongation",
    "fillers": "filler",
    "filler_words": "filler",
    "rhythm": "rhythm",
}

def get_fault_rank(blocks: int, repetitions: int, prolongations: int, fillers: int) -> List[str]:
    """
    Return faults sorted from biggest to smallest, mapped to hint_type strings.
    Example return: ['repetition', 'filler', 'block']
    """
    faults = {
        "block": blocks,
        "repetition": repetitions,
        "prolongation": prolongations,
        "filler": fillers,
    }
    sorted_faults = sorted(faults.items(), key=lambda x: x[1], reverse=True)
    # only include faults with a positive count
    return [f for f, v in sorted_faults if v > 0]

def get_hint_by_type(db: Session, hint_type: str, language_code: str = "en") -> Optional[Hint]:
    """Return first matching hint for a type+language, or None."""
    if not hint_type:
        return None
    return (
        db.query(Hint)
          .filter(Hint.hint_type == hint_type, Hint.language_code == language_code)
          .first()
    )

def get_rhythm_hint(db: Session, language_code: str = "en") -> Optional[Hint]:
    """Return the rhythm hint for the language (if any)."""
    return (
        db.query(Hint)
          .filter(Hint.hint_type == "rhythm", Hint.language_code == language_code)
          .first()
    )
