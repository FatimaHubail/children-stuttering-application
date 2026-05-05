from sqlalchemy import (
    Column,
    Integer,
    String,
    ForeignKey,
    DateTime,
    Text,
    Float,
    Boolean,
    UniqueConstraint,
)
from sqlalchemy.sql import func
from sqlalchemy.orm import relationship
from .database import Base

# --- Users & Kids ---
class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    first_name = Column(String(100), nullable=False)
    last_name = Column(String(100), nullable=False)
    email = Column(String(255), unique=True, nullable=False)
    password_hash = Column(Text, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    # Relationship: One parent can have many kids
    kids = relationship("Kid", back_populates="parent", cascade="all, delete")


class Kid(Base):
    __tablename__ = "kids"

    id = Column(Integer, primary_key=True, index=True)
    parent_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"))
    first_name = Column(String(100), nullable=False)
    last_name = Column(String(100), nullable=False)
    age = Column(Integer)
    level = Column(Integer, default=1)
    gender = Column(String(10), nullable=True)
    preferred_avatar = Column(String(100), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    parent = relationship("User", back_populates="kids")
    progress = relationship("KidStoryProgress", back_populates="kid", cascade="all, delete")
    attempts = relationship("SpeechAttempt", back_populates="kid", cascade="all, delete")


# --- Hard Letters ---
class HardLetter(Base):
    __tablename__ = "hard_letters"
    id = Column(Integer, primary_key=True, index=True)
    letter = Column(String(1), nullable=False)


class KidHardLetter(Base):
    __tablename__ = "kid_hard_letters"
    id = Column(Integer, primary_key=True, index=True)
    kid_id = Column(Integer, ForeignKey("kids.id", ondelete="CASCADE"))
    letter_id = Column(Integer, ForeignKey("hard_letters.id", ondelete="CASCADE"))


# --- Stories ---
class Story(Base):
    __tablename__ = "stories"
    id = Column(Integer, primary_key=True, index=True)
    level = Column(Integer, nullable=False)
    sentence_count = Column(Integer, default=0)  
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    localizations = relationship("StoryLocalization", back_populates="story", cascade="all, delete")
    sentences = relationship("StorySentence", back_populates="story", cascade="all, delete")
    images = relationship("StoryImage", back_populates="story", cascade="all, delete")


class StoryLocalization(Base):
    __tablename__ = "story_localizations"
    id = Column(Integer, primary_key=True, index=True)
    story_id = Column(Integer, ForeignKey("stories.id", ondelete="CASCADE"))
    language_code = Column(String(5), nullable=False)
    title_localized = Column(Text, nullable=False)
    description_localized = Column(Text)
    cover_image = Column(Text)

    story = relationship("Story", back_populates="localizations")


# --- Sentences ---
class StorySentence(Base):
    __tablename__ = "story_sentences"
    id = Column(Integer, primary_key=True, index=True)
    story_id = Column(Integer, ForeignKey("stories.id", ondelete="CASCADE"))
    order_index = Column(Integer, nullable=False)
    turn_type = Column(String(20), nullable=False)  # narrator/kid
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    story = relationship("Story", back_populates="sentences")
    localizations = relationship("SentenceLocalization", back_populates="sentence", cascade="all, delete")
    attempts = relationship("SpeechAttempt", back_populates="sentence", cascade="all, delete")
    images = relationship("SentenceImage", back_populates="sentence", cascade="all, delete")


class SentenceLocalization(Base):
    __tablename__ = "sentence_localizations"
    id = Column(Integer, primary_key=True, index=True)
    sentence_id = Column(Integer, ForeignKey("story_sentences.id", ondelete="CASCADE"))
    language_code = Column(String(5), nullable=False)
    text_localized = Column(Text, nullable=False)
    audio_file = Column(Text)

    sentence = relationship("StorySentence", back_populates="localizations")


# --- Images ---
class StoryImage(Base):
    __tablename__ = "story_images"
    id = Column(Integer, primary_key=True, index=True)
    story_id = Column(Integer, ForeignKey("stories.id", ondelete="CASCADE"))
    image_path = Column(Text, nullable=False)

    story = relationship("Story", back_populates="images")
    sentence_links = relationship("SentenceImage", back_populates="image", cascade="all, delete")


class SentenceImage(Base):
    __tablename__ = "sentence_images"
    sentence_id = Column(Integer, ForeignKey("story_sentences.id", ondelete="CASCADE"), primary_key=True)
    image_id = Column(Integer, ForeignKey("story_images.id", ondelete="CASCADE"), primary_key=True)

    sentence = relationship("StorySentence", back_populates="images", viewonly=True)
    image = relationship("StoryImage", back_populates="sentence_links", viewonly=True)


# --- Progress ---
class KidStoryProgress(Base):
    __tablename__ = "kid_story_progress"
    id = Column(Integer, primary_key=True, index=True)
    kid_id = Column(Integer, ForeignKey("kids.id", ondelete="CASCADE"))
    story_id = Column(Integer, ForeignKey("stories.id", ondelete="CASCADE"))
    current_sentence_id = Column(Integer, ForeignKey("story_sentences.id"), nullable=True)
    progress_percentage = Column(Float, default=0.0)
    completed = Column(Boolean, default=False)
    score = Column(Float)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    kid = relationship("Kid", back_populates="progress")


class Hint(Base):
    __tablename__ = "hints"
    id = Column(Integer, primary_key=True, index=True)
    language_code = Column(String(5), nullable=False)
    hint_type = Column(String(50), nullable=False)
    hint_text = Column(Text, nullable=False)
    audio_path = Column(Text, nullable=True)


# --- Speech Attempts ---
class SpeechAttempt(Base):
    __tablename__ = "speech_attempts"
    id = Column(Integer, primary_key=True, index=True)
    kid_id = Column(Integer, ForeignKey("kids.id", ondelete="CASCADE"))
    sentence_id = Column(Integer, ForeignKey("story_sentences.id", ondelete="CASCADE"))
    attempt_number = Column(Integer, nullable=False)
    audio_file = Column(Text)
    repetitions = Column(Integer)
    blocks = Column(Integer)
    filler_words = Column(Integer)
    prolongations = Column(Integer)
    score = Column(Float)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    kid = relationship("Kid", back_populates="attempts")
    sentence = relationship("StorySentence", back_populates="attempts")


# --- Kid unlocked levels ---
class KidUnlockedLevel(Base):
    __tablename__ = "kid_unlocked_levels"
    id = Column(Integer, primary_key=True)
    kid_id = Column(Integer, ForeignKey("kids.id", ondelete="CASCADE"), nullable=False)
    level = Column(Integer, nullable=False)
    unlocked_at = Column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (UniqueConstraint("kid_id", "level", name="uq_kid_level"),)
