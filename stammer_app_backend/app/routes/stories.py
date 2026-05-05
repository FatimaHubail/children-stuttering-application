from fastapi import APIRouter, Depends, Form, UploadFile, File, HTTPException, Request
from sqlalchemy.orm import Session
from pathlib import Path
import shutil, uuid
from typing import List
import os

from app import models, schemas
from app.database import get_db
from app.utils.auth import get_current_user, verify_token 

router = APIRouter(prefix="/stories", tags=["Stories"])


# ---------- Utility to save uploaded file ----------
def save_file(upload: UploadFile, folder: str) -> str:
    ext = Path(upload.filename).suffix
    filename = f"{uuid.uuid4()}{ext}"
    path = Path(f"static/{folder}") / filename
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "wb") as buffer:
        shutil.copyfileobj(upload.file, buffer)
    # ✅ return path that starts with /static so FastAPI can serve it
    return f"/static/{folder}/{filename}"


# ---------- Create Story ----------
@router.post("/")
async def create_story(
    level: int = Form(...),
    db: Session = Depends(get_db)
):
    story = models.Story(level=level)
    db.add(story)
    db.commit()
    db.refresh(story)
    return {"story_id": story.id, "message": "Story created"}


# ---------- Add Story Localization ----------
@router.post("/{story_id}/localizations")
async def add_story_localization(
    story_id: int,
    language_code: str = Form(...),   # "en" or "ar"
    title_localized: str = Form(...),
    description_localized: str = Form(None),
    cover_image: UploadFile = File(...),
    db: Session = Depends(get_db)
):
    # check story exists
    story = db.query(models.Story).filter(models.Story.id == story_id).first()
    if not story:
        raise HTTPException(status_code=404, detail="Story not found")

    cover_path = save_file(cover_image, "images/covers")

    localization = models.StoryLocalization(
        story_id=story_id,
        language_code=language_code,
        title_localized=title_localized,
        description_localized=description_localized,
        cover_image=cover_path
    )
    db.add(localization)
    db.commit()
    db.refresh(localization)

    return {"localization_id": localization.id, "message": "Localization added"}


# ---------- Add Multiple Images to Story ----------
@router.post("/{story_id}/images")
async def add_story_images(
    story_id: int,
    images: List[UploadFile] = File(...),
    db: Session = Depends(get_db)
):
    story = db.query(models.Story).filter(models.Story.id == story_id).first()
    if not story:
        raise HTTPException(status_code=404, detail="Story not found")

    saved_images = []
    for image in images:
        image_path = save_file(image, "images")
        story_image = models.StoryImage(story_id=story_id, image_path=image_path)
        db.add(story_image)
        db.commit()
        db.refresh(story_image)
        saved_images.append({"id": story_image.id, "path": image_path})

    return {"story_id": story_id, "images": saved_images, "message": "Story images added"}


# ---------- Get Stories (with full URLs) ----------
@router.get("/", response_model=List[schemas.StoryResponse])
async def get_stories(
    request: Request,                     # ✅ added
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    kid = db.query(models.Kid).filter(models.Kid.parent_id == current_user.id).first()
    if not kid:
        raise HTTPException(
            status_code=403,
            detail="Please add your child before viewing stories."
        )

    child_level = kid.level
    stories = db.query(models.Story).order_by(models.Story.level).all()

    base_url = str(request.base_url).rstrip('/')  

    result = []
    for story in stories:
        # ✅ Get kid's progress if exists
        progress = (
            db.query(models.KidStoryProgress)
            .filter(
                models.KidStoryProgress.kid_id == kid.id,
                models.KidStoryProgress.story_id == story.id
            )
            .first()
        )

        # ✅ Fix cover_image URL for each localization
        localizations = []
        for loc in story.localizations:
            cover = loc.cover_image
            if cover and cover.startswith("/"):
                cover = f"{base_url}{cover}"
            localizations.append({
                "id": loc.id,
                "language_code": loc.language_code,
                "title_localized": loc.title_localized,
                "description_localized": loc.description_localized,
                "cover_image": cover,
            })

               # compute sentence_count safely: prefer DB column if not None,
        # otherwise infer from related sentences relationship.
        if getattr(story, "sentence_count", None) is not None:
            sentence_count = int(story.sentence_count)
        else:
            # guard if relationship is None
            try:
                sentence_count = len(story.sentences or [])
            except Exception:
                sentence_count = None

        result.append({
            "id": story.id,
            "level": story.level,
            "locked": story.level > child_level,
            "created_at": story.created_at,
            "updated_at": story.updated_at,
            "localizations": localizations,
            "progress_percentage": progress.progress_percentage if progress else 0.0,
            "sentence_count": sentence_count,
        })


    return result
