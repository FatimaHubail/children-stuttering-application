# app/routers/users.py
from typing import Any, Dict, Optional

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel
from sqlalchemy.orm import Session
from sqlalchemy.exc import IntegrityError
from passlib.context import CryptContext
from datetime import timedelta

from app import models, schemas
from app.database import get_db
from app.utils.auth import create_access_token, get_current_user

# Password hashing context
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

router = APIRouter(prefix="/users", tags=["Users"])

# ---------------------------
# Helper utilities
# ---------------------------
def normalize_email(email: Optional[str]) -> str:
    return (email or "").strip().lower()

def basic_password_policy(password: Optional[str]) -> None:
    """
    Raise HTTPException if the password doesn't meet policy.
    Extend as needed (length, complexity, banned passwords).
    """
    if not password or len(password) < 8:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Password must be at least 8 characters long."
        )

# ---------------------------
# Signup (minimal-change approach)
# ---------------------------
@router.post("/signup", response_model=schemas.UserResponse, status_code=status.HTTP_201_CREATED)
def signup(payload: Dict[str, Any], db: Session = Depends(get_db)):
    """
    Minimal signup endpoint that validates password confirmation server-side,
    hashes the password, normalizes email, and creates the user.
    Expects JSON body with keys:
      - first_name
      - last_name
      - email
      - password
      - password_confirm
    NOTE: password_confirm is NOT stored in DB.
    """
    # --- extract and normalize ---
    first_name = (payload.get("first_name") or "").strip()
    last_name = (payload.get("last_name") or "").strip()
    email = normalize_email(payload.get("email"))
    password = payload.get("password")
    password_confirm = payload.get("password_confirm")

    # --- required fields check ---
    if not all([first_name, last_name, email, password, password_confirm]):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="first_name, last_name, email, password and password_confirm are required."
        )

    # --- password confirmation ---
    if password != password_confirm:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Passwords do not match.")

    # --- basic password policy ---
    basic_password_policy(password)

    # --- normalize and check existing user ---
    existing = db.query(models.User).filter(models.User.email == email).first()
    if existing:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already registered.")

    # --- hash and create user ---
    hashed_pw = pwd_context.hash(password)

    new_user = models.User(
        first_name=first_name,
        last_name=last_name,
        email=email,
        password_hash=hashed_pw,
    )

    db.add(new_user)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already registered.")
    db.refresh(new_user)

    # Return created user (schemas.UserResponse must exclude password_hash)
    return new_user

# ---------------------------
# Login
# ---------------------------
@router.post("/login", status_code=status.HTTP_200_OK)
def login_user(credentials: Dict[str, str], db: Session = Depends(get_db)):
    """
    Expects JSON body:
      { "email": "...", "password": "..." }

    Returns an access token and a minimal user object on success.
    """
    email = normalize_email(credentials.get("email"))
    password = credentials.get("password")

    if not email or not password:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email and password are required.")

    user = db.query(models.User).filter(models.User.email == email).first()
    if not user or not pwd_context.verify(password, user.password_hash):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid email or password.")

    # Token expiry (adjust as needed)
    access_token_expires = timedelta(minutes=60 * 24)  # 24 hours
    access_token = create_access_token(data={"sub": str(user.id)}, expires_delta=access_token_expires)

    return {
        "access_token": access_token,
        "token_type": "bearer",
        "user": {
            "id": user.id,
            "first_name": user.first_name,
            "last_name": user.last_name,
            "email": user.email
        }
    }

# ---------------------------
# Get current user (protected)
# ---------------------------
@router.get("/me", response_model=schemas.UserResponse)
def get_current_user_info(
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Returns the current authenticated user's profile.
    get_current_user should load the user from token and raise 401 when invalid.
    """
    user = db.query(models.User).filter(models.User.id == current_user.id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    # optionally preload kids if your UserResponse expects it
    # user.kids = db.query(models.Kid).filter(models.Kid.parent_id == user.id).all()
    return user


# PATCH /users/me/password
from fastapi import Body

@router.patch("/me/password", status_code=status.HTTP_200_OK)
def change_current_user_password(
    payload: Dict[str, str] = Body(...),
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Change password for the current authenticated user.
    Expects JSON:
    {
      "current_password": "...",
      "new_password": "...",
      "new_password_confirm": "..."
    }
    """
    current_pw = payload.get("current_password")
    new_pw = payload.get("new_password")
    new_pw_confirm = payload.get("new_password_confirm")

    if not current_pw or not new_pw or not new_pw_confirm:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="current_password, new_password and new_password_confirm are required.")

    if new_pw != new_pw_confirm:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="New passwords do not match.")

    # Verify current password
    user = db.query(models.User).filter(models.User.id == current_user.id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    if not pwd_context.verify(current_pw, user.password_hash):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Current password is incorrect.")

    # Password policy (reuse your helper)
    basic_password_policy(new_pw)

    # Hash and save
    user.password_hash = pwd_context.hash(new_pw)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Failed to update password (DB error).")

    return {"message": "Password updated successfully."}





# ---------------------------
# Get other user by id (public/protected as you prefer)
# ---------------------------
@router.get("/{user_id}", response_model=schemas.UserResponse)
def get_user(user_id: int, db: Session = Depends(get_db)):
    user = db.query(models.User).filter(models.User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    return user

# ---------------------------
# Update endpoints
# ---------------------------

# Schema for partial updates (PATCH /users/me)
class UserUpdate(BaseModel):
    first_name: Optional[str] = None
    last_name: Optional[str] = None
    email: Optional[str] = None

@router.patch("/me", response_model=schemas.UserResponse)
def patch_current_user(
    update_data: UserUpdate,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Partial update for the currently authenticated user.
    Accepts any subset of first_name, last_name, email.
    """
    user = db.query(models.User).filter(models.User.id == current_user.id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    if update_data.first_name is not None:
        user.first_name = update_data.first_name.strip()

    if update_data.last_name is not None:
        user.last_name = update_data.last_name.strip()

    if update_data.email is not None:
        new_email = (update_data.email or "").strip().lower()
        # Check for email uniqueness
        existing = db.query(models.User).filter(models.User.email == new_email, models.User.id != user.id).first()
        if existing:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already in use.")
        user.email = new_email

    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Failed to update (DB integrity).")

    db.refresh(user)
    return user

# Schema for full update (PUT /users/{user_id}) - requires the same authenticated user
class UserPut(BaseModel):
    first_name: str
    last_name: str
    email: str

@router.put("/{user_id}", response_model=schemas.UserResponse)
def put_user(
    user_id: int,
    payload: UserPut,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user)
):
    """
    Full replace/update for a user by id.
    Only the user themself (current_user.id == user_id) may call this endpoint.
    """
    # Prevent users from updating other users
    if int(current_user.id) != int(user_id):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized to update this user.")

    user = db.query(models.User).filter(models.User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    # Normalize and apply
    user.first_name = (payload.first_name or "").strip()
    user.last_name = (payload.last_name or "").strip()
    new_email = (payload.email or "").strip().lower()

    existing = db.query(models.User).filter(models.User.email == new_email, models.User.id != user.id).first()
    if existing:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already in use.")

    user.email = new_email

    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Failed to update (DB integrity).")

    db.refresh(user)
    return user
