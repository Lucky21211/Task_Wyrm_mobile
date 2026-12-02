from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, EmailStr
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import create_access_token, hash_password, verify_password
from app.db.session import get_db_session
from app.dependencies.auth import get_current_user
from app.models.user import User

router = APIRouter()


class RegisterRequest(BaseModel):
    name: str
    email: EmailStr
    password: str


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


@router.post('/register', status_code=status.HTTP_201_CREATED)
async def register(
    payload: RegisterRequest,
    db: AsyncSession = Depends(get_db_session),
):
    existing = await db.scalar(
        select(User).where(User.email == payload.email)
    )
    if existing:
        raise HTTPException(
            status_code=400,
            detail='Пользователь с таким email уже существует',
        )

    user = User(
        external_id=payload.email,
        email=payload.email,
        display_name=payload.name,
        auth_provider='jwt',
        password_hash=hash_password(payload.password),
    )

    db.add(user)
    await db.commit()
    await db.refresh(user)

    token = create_access_token(str(user.id))

    return {
        'access_token': token,
        'token_type': 'bearer',
        'user': {
            'id': str(user.id),
            'email': user.email,
            'name': user.display_name,
        },
    }


@router.post('/login')
async def login(
    payload: LoginRequest,
    db: AsyncSession = Depends(get_db_session),
):
    user = await db.scalar(
        select(User).where(User.email == payload.email)
    )
    if not user:
        raise HTTPException(
            status_code=401,
            detail='Неверный email или пароль',
        )

    if not verify_password(payload.password, user.password_hash):
        raise HTTPException(
            status_code=401,
            detail='Неверный email или пароль',
        )

    token = create_access_token(str(user.id))

    return {
        'access_token': token,
        'token_type': 'bearer',
        'user': {
            'id': str(user.id),
            'email': user.email,
            'name': user.display_name,
        },
    }


@router.get('/me')
async def get_me(
    current_user: User = Depends(get_current_user),
):
    return {
        'id': str(current_user.id),
        'email': current_user.email,
        'name': current_user.display_name,
    }