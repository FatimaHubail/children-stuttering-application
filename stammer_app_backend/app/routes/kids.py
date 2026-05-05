# app/routers/kids.py
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError

from app import models, schemas
from app.database import get_db
from app.utils.auth import get_current_user

router = APIRouter(prefix="/kids", tags=["Kids"])


# ---------- Helpers / Defaults ----------
BOY_AVATAR = "/static/avatars/boy_default.png"
GIRL_AVATAR = "/static/avatars/girl_default.png"
DEFAULT_AVATAR = "/static/avatars/default.png"


def _select_default_avatar(gender: Optional[str]) -> str:
    if gender and gender.lower() == "male":
        return BOY_AVATAR
    if gender and gender.lower() == "female":
        return GIRL_AVATAR
    return DEFAULT_AVATAR


# ---------- Create Kid ----------
@router.post("/", response_model=schemas.KidResponse, status_code=status.HTTP_201_CREATED)
def create_kid(
    kid: schemas.KidCreate,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Create a new kid linked to the authenticated parent.
    Uses default avatars depending on provided gender if preferred_avatar not provided.
    """
    selected_avatar = kid.preferred_avatar or _select_default_avatar(kid.gender)

    new_kid = models.Kid(
        parent_id=current_user.id,
        first_name=(kid.first_name or "").strip(),
        last_name=(kid.last_name or "").strip(),
        gender=(kid.gender or "").strip() if kid.gender is not None else None,
        age=kid.age,
        preferred_avatar=selected_avatar,
        level=kid.level or 1,  # keep provided level or default to 1
    )

    db.add(new_kid)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Failed to create kid (DB error).")
    db.refresh(new_kid)
    return new_kid


# ---------- Get Kids for Parent (root) ----------
@router.get("/", response_model=List[schemas.KidResponse])
def get_kids_for_parent(
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Returns all kids that belong to the authenticated parent.
    Note: this uses GET /kids/ which your frontend can call.
    """
    kids = db.query(models.Kid).filter(models.Kid.parent_id == current_user.id).all()
    return kids


# ---------- Get Kids for Parent (explicit /me) ----------
@router.get("/me", response_model=List[schemas.KidResponse])
def get_my_kids(
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Convenience route: GET /kids/me
    """
    return get_kids_for_parent(db=db, current_user=current_user)


# ---------- Partial update (PATCH) ----------
@router.patch("/{kid_id}", response_model=schemas.KidResponse)
def patch_kid(
    kid_id: int,
    payload: schemas.KidUpdate,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Partial update for a kid. Only the parent who owns the kid can modify it.
    """
    kid = db.query(models.Kid).filter(models.Kid.id == kid_id).first()
    if not kid:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Kid not found")

    if int(kid.parent_id) != int(current_user.id):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized to modify this kid")

    if payload.first_name is not None:
        kid.first_name = payload.first_name.strip()
    if payload.last_name is not None:
        kid.last_name = payload.last_name.strip()
    if payload.gender is not None:
        kid.gender = payload.gender.strip()
        # optionally update default avatar when gender changed and no custom avatar set
        if not kid.preferred_avatar or kid.preferred_avatar in (BOY_AVATAR, GIRL_AVATAR, DEFAULT_AVATAR):
            kid.preferred_avatar = _select_default_avatar(payload.gender)
    if payload.age is not None:
        kid.age = payload.age
    if hasattr(payload, "preferred_avatar") and payload.preferred_avatar is not None:
        # allow clearing avatar by sending null in payload (if desired)
        kid.preferred_avatar = payload.preferred_avatar

    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Failed to update kid (DB error).")

    db.refresh(kid)
    return kid


# ---------- Full update (PUT) ----------
@router.put("/{kid_id}", response_model=schemas.KidResponse)
def put_kid(
    kid_id: int,
    payload: schemas.KidCreate,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Full replace/update for a kid. Parent must own the kid.
    Expects all required fields in payload (KidCreate).
    """
    kid = db.query(models.Kid).filter(models.Kid.id == kid_id).first()
    if not kid:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Kid not found")

    if int(kid.parent_id) != int(current_user.id):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized to modify this kid")

    kid.first_name = (payload.first_name or "").strip()
    kid.last_name = (payload.last_name or "").strip()
    kid.gender = (payload.gender or "").strip() if payload.gender is not None else None
    kid.age = payload.age
    kid.preferred_avatar = payload.preferred_avatar or _select_default_avatar(payload.gender)
    kid.level = payload.level or kid.level

    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Failed to update kid (DB error).")

    db.refresh(kid)
    return kid


# ---------- Delete a kid ----------
@router.delete("/{kid_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_kid(
    kid_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    kid = db.query(models.Kid).filter(models.Kid.id == kid_id).first()
    if not kid:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Kid not found")

    if int(kid.parent_id) != int(current_user.id):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized to delete this kid")

    db.delete(kid)
    db.commit()
    return None
