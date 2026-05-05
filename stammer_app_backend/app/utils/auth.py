from datetime import datetime, timedelta
from jose import JWTError, jwt
from fastapi import HTTPException, Header, Depends
from sqlalchemy.orm import Session
from app import models
from app.database import get_db

# ---------- CONFIG ----------
SECRET_KEY = "supersecretkey"  # ⚠️ Change to a secure random key in production
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 60 * 24  # 1 day


# ---------- CREATE TOKEN ----------
def create_access_token(data: dict, expires_delta: timedelta | None = None):
    to_encode = data.copy()
    expire = datetime.utcnow() + (expires_delta or timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES))
    to_encode.update({"exp": expire})
    encoded_jwt = jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)
    return encoded_jwt


# ---------- VERIFY TOKEN ----------
def verify_token(token: str):
    """Decode JWT and return user_id if valid, else raise 401."""
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        user_id = payload.get("sub")
        if not user_id:
            raise HTTPException(status_code=401, detail="Invalid token: missing user_id")
        return int(user_id)
    except JWTError:
        raise HTTPException(status_code=401, detail="Invalid or expired token")


# ---------- GET CURRENT USER ----------
def get_current_user(
    authorization: str = Header(None, convert_underscores=False),
    db: Session = Depends(get_db)
):
    """
    Extract Bearer token from 'Authorization' header, verify it,
    and return the corresponding User from the DB.
    """
    if not authorization:
        raise HTTPException(status_code=401, detail="Authorization header missing")

    # Expect: "Authorization: Bearer <token>"
    parts = authorization.split()
    if len(parts) != 2 or parts[0].lower() != "bearer":
        raise HTTPException(status_code=401, detail="Invalid authorization format")

    token = parts[1]
    user_id = verify_token(token)

    user = db.query(models.User).filter(models.User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    return user
