from dataclasses import dataclass

from fastapi import Depends, Header, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.db.session import get_db
from app.modules.users.models import User
from app.modules.users.service import sync_user_from_auth


@dataclass
class AuthUser:
    uid: str
    email: str | None = None
    display_name: str | None = None


async def get_auth_user(
    authorization: str | None = Header(default=None),
) -> AuthUser:
    if settings.AUTH_MODE == "mock":
        return AuthUser(
            uid="mock-user-1",
            email="mock@example.com",
            display_name="Mock User",
        )

    if not authorization:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authorization header is missing",
        )

    if not authorization.startswith("Bearer "):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid authorization header format",
        )

    token = authorization.replace("Bearer ", "").strip()

    # Пока делаем заглушку под Firebase
    # Позже сюда добавим verify_id_token(...)
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token is empty",
        )

    return AuthUser(
        uid="firebase-user-temp",
        email="temp@example.com",
        display_name="Temp Firebase User",
    )


async def get_current_user(
    auth_user: AuthUser = Depends(get_auth_user),
    db: AsyncSession = Depends(get_db),
) -> User:
    user = await sync_user_from_auth(
        db=db,
        external_id=auth_user.uid,
        email=auth_user.email,
        display_name=auth_user.display_name,
    )
    return user