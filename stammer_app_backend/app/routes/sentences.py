
from fastapi import APIRouter, Depends, Form, UploadFile, File, HTTPException
from sqlalchemy.orm import Session
from pathlib import Path
import shutil, uuid
from app import models
from app.database import get_db

router = APIRouter(prefix="/sentences", tags=["Sentences"])


# ---------------- Utility function to save uploaded files ----------------
def save_file(upload: UploadFile, folder: str) -> str:
    ext = Path(upload.filename).suffix
    filename = f"{uuid.uuid4()}{ext}"
    path = Path(f"static/{folder}") / filename
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "wb") as buffer:
        shutil.copyfileobj(upload.file, buffer)
    return f"/static/{folder}/{filename}"


# ---------- 1. Create a sentence (Story_Sentences) ----------
@router.post("/{story_id}")
async def create_sentence(
    story_id: int,
    order_index: int = Form(...),
    turn_type: str = Form(...),  # "narrator" or "kid"
    db: Session = Depends(get_db)
):
    story = db.query(models.Story).filter(models.Story.id == story_id).first()
    if not story:
        raise HTTPException(status_code=404, detail="Story not found")

    sentence = models.StorySentence(
        story_id=story_id,
        order_index=order_index,
        turn_type=turn_type
    )
    db.add(sentence)
    db.commit()
    db.refresh(sentence)

    return {"sentence_id": sentence.id, "message": "Sentence created"}


# ---------- 2. Add a sentence localization (Sentence_Localizations) ----------
@router.post("/localizations/{sentence_id}")
async def add_sentence_localization(
    sentence_id: int,
    language_code: str = Form(...),   # "en" or "ar"
    text_localized: str = Form(...),
    audio_file: UploadFile = File(...),
    db: Session = Depends(get_db)
):
    sentence = db.query(models.StorySentence).filter(models.StorySentence.id == sentence_id).first()
    if not sentence:
        raise HTTPException(status_code=404, detail="Sentence not found")

    audio_path = save_file(audio_file, "audio")

    localization = models.SentenceLocalization(
        sentence_id=sentence_id,
        language_code=language_code,
        text_localized=text_localized,
        audio_file=audio_path
    )
    db.add(localization)
    db.commit()
    db.refresh(localization)

    return {"localization_id": localization.id, "message": "Sentence localization added"}


# ---------- 3. Add an image to a sentence (Sentence_Images + Story_Images) ----------
@router.post("/images/{sentence_id}")
async def add_sentence_image(
    sentence_id: int,
    image: UploadFile = File(...),
    db: Session = Depends(get_db)
):
    sentence = db.query(models.StorySentence).filter(models.StorySentence.id == sentence_id).first()
    if not sentence:
        raise HTTPException(status_code=404, detail="Sentence not found")

    # Save image
    image_path = save_file(image, "images")

    # Create story_image
    story_image = models.StoryImage(story_id=sentence.story_id, image_path=image_path)
    db.add(story_image)
    db.commit()
    db.refresh(story_image)

    # Link sentence <-> image
    link = models.sentence_images.insert().values(
        sentence_id=sentence.id,
        image_id=story_image.id
    )
    db.execute(link)
    db.commit()

    return {"image_id": story_image.id, "message": "Sentence image added"}


# ---------- 4. Update a sentence localization ----------
@router.put("/localizations/{localization_id}")
async def update_sentence_localization(
    localization_id: int,
    language_code: str = Form(None),   # optional
    text_localized: str = Form(None),  # optional
    audio_file: UploadFile = File(None),  # optional
    db: Session = Depends(get_db)
):
    localization = db.query(models.SentenceLocalization).filter(
        models.SentenceLocalization.id == localization_id
    ).first()

    if not localization:
        raise HTTPException(status_code=404, detail="Sentence localization not found")

    # Update fields only if provided
    if language_code is not None:
        localization.language_code = language_code
    if text_localized is not None:
        localization.text_localized = text_localized
    if audio_file is not None:
        audio_path = save_file(audio_file, "audio")
        localization.audio_file = audio_path

    db.commit()
    db.refresh(localization)

    return {
        "localization_id": localization.id,
        "sentence_id": localization.sentence_id,
        "language_code": localization.language_code,
        "text_localized": localization.text_localized,
        "audio_file": localization.audio_file,
        "message": "Sentence localization updated"
    }



# ---------- 5. Get all sentences for a story (used by Flutter) ----------
from fastapi import Request  # add this import at the top if not already there

@router.get("/{story_id}")
async def get_sentences(story_id: int, request: Request, db: Session = Depends(get_db)):
    story = db.query(models.Story).filter(models.Story.id == story_id).first()
    if not story:
        raise HTTPException(status_code=404, detail="Story not found")

    sentences = (
        db.query(models.StorySentence)
        .filter(models.StorySentence.story_id == story_id)
        .order_by(models.StorySentence.order_index)
        .all()
    )

    if not sentences:
        raise HTTPException(status_code=404, detail="No sentences found for this story")
    base_url = str(request.base_url).rstrip("/")

    result = []

    for s in sentences:
        # Get localizations
        localizations = db.query(models.SentenceLocalization).filter(
            models.SentenceLocalization.sentence_id == s.id
        ).all()

        loc_data = {}
        for loc in localizations:
            audio_path = (
                f"{base_url}{loc.audio_file}"
                if loc.audio_file and loc.audio_file.startswith("/static/")
                else loc.audio_file
            )
            loc_data[loc.language_code] = {
                "text": loc.text_localized,
                "audio": audio_path,
            }

        # Get images
        sentence_images = (
            db.query(models.StoryImage.image_path)
            .join(models.SentenceImage, models.SentenceImage.image_id == models.StoryImage.id)
            .filter(models.SentenceImage.sentence_id == s.id)
            .all()
        )

        image_paths = []
        for (path,) in sentence_images:
            if path.startswith("/static/"):
                image_paths.append(f"{base_url}{path}")
            else:
                image_paths.append(path)

        result.append({
            "id": s.id,
            "story_id": s.story_id,
            "order_index": s.order_index,
            "turn_type": s.turn_type,
            "images": image_paths,
            "localizations": loc_data,
        })

    return result




# ---------- NEW: Link an existing StoryImage to a Sentence ----------
@router.post("/link-image/{sentence_id}/{image_id}")
async def link_existing_image(
    sentence_id: int,
    image_id: int,
    db: Session = Depends(get_db)
):
    sentence = db.query(models.StorySentence).filter(models.StorySentence.id == sentence_id).first()
    if not sentence:
        raise HTTPException(status_code=404, detail="Sentence not found")

    image = db.query(models.StoryImage).filter(models.StoryImage.id == image_id).first()
    if not image:
        raise HTTPException(status_code=404, detail="Image not found")

    existing_link = (
        db.query(models.SentenceImage)
        .filter_by(sentence_id=sentence_id, image_id=image_id)
        .first()
    )
    if existing_link:
        return {"message": "This image is already linked to the sentence."}

    link = models.SentenceImage(sentence_id=sentence_id, image_id=image_id)
    db.add(link)
    db.commit()

    return {
        "message": "Image linked successfully.",
        "sentence_id": sentence_id,
        "image_id": image_id,
    }
