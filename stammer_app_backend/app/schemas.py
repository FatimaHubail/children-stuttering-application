# app/schemas.py
from pydantic import BaseModel
from typing import List, Optional

# ---------- KIDS ----------
class KidBase(BaseModel):
    first_name: str
    last_name: str
    age: Optional[int] = None
    level: int = 1
    gender: Optional[str] = None

class KidCreate(KidBase):
    preferred_avatar: Optional[str] = None

class KidUpdate(BaseModel):
    first_name: Optional[str] = None
    last_name: Optional[str] = None
    age: Optional[int] = None
    level: Optional[int] = None
    gender: Optional[str] = None
    preferred_avatar: Optional[str] = None

class KidResponse(KidBase):
    id: int
    parent_id: int
    preferred_avatar: Optional[str] = None

    class Config:
        orm_mode = True


# ---------- USERS ----------
class UserBase(BaseModel):
    first_name: str
    last_name: str
    email: str

class UserCreate(UserBase):
    password: str

class UserResponse(UserBase):
    id: int
    kids: List[KidResponse] = []  # read-only list coming from orm

    class Config:
        orm_mode = True


# ---------- STORIES ----------
class StoryLocalizationBase(BaseModel):
    language_code: str
    title_localized: str
    description_localized: Optional[str] = None
    cover_image: Optional[str] = None

class StoryLocalizationCreate(StoryLocalizationBase):
    pass

class StoryLocalizationResponse(StoryLocalizationBase):
    id: int

    class Config:
        orm_mode = True


class StoryBase(BaseModel):
    level: int

class StoryCreate(StoryBase):
    localizations: List[StoryLocalizationCreate]

class StoryResponse(StoryBase):
    id: int
    localizations: List[StoryLocalizationResponse] = []
    locked: Optional[bool] = False
    progress_percentage: float = 0.0
    sentence_count: Optional[int] = None

    class Config:
        from_attributes = True
