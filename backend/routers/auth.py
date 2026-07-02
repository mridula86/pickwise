from fastapi import APIRouter, Depends, HTTPException, status
from datetime import timedelta
from models.schemas import UserCreate, UserLogin, Token, UserOut
from utils import database as db
from utils.auth import hash_password, verify_password, create_access_token, get_current_user
from utils.config import settings

router = APIRouter(prefix="/auth", tags=["auth"])


@router.get("/setup")
async def setup_status():
    """Returns whether initial HR account setup is still needed."""
    return {"needs_setup": not db.has_any_user()}


@router.post("/register", response_model=UserOut, status_code=201)
async def register(data: UserCreate):
    if db.has_any_user():
        raise HTTPException(
            status_code=403,
            detail="HR account already configured. This system supports only one HR account. Please sign in."
        )
    user = db.create_user(
        email=data.email,
        hashed_password=hash_password(data.password),
        company_name=data.company_name,
        full_name=data.full_name
    )
    if not user:
        raise HTTPException(status_code=409, detail="Email already registered")
    return user


@router.post("/login", response_model=Token)
async def login(data: UserLogin):
    user = db.get_user_by_email(data.email)
    if not user or not verify_password(data.password, user["hashed_password"]):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password"
        )
    token = create_access_token(
        {"sub": user["email"]},
        timedelta(minutes=settings.access_token_expire_minutes)
    )
    return {"access_token": token, "token_type": "bearer"}


@router.get("/me", response_model=UserOut)
async def me(current_user: dict = Depends(get_current_user)):
    return {k: v for k, v in current_user.items() if k != "hashed_password"}
