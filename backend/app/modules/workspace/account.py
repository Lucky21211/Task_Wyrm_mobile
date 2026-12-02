import hashlib
import hmac
import secrets
import time

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import delete, select

from app.core.security import hash_password, verify_password
from app.models.cloud import RecoveryKey
from app.models.user import User
from app.modules.workspace.router import DB, Member, snapshot

router = APIRouter()


class Password(BaseModel):
    password: str = Field(min_length=1, max_length=72)


class Reset(BaseModel):
    email: EmailStr
    code: str = Field(min_length=10, max_length=100)
    new_password: str = Field(min_length=8, max_length=72)


@router.get('/account/export')
async def export(db: DB, user: Member):
    return await snapshot(db, user)


@router.post('/account/recovery-key')
async def recovery_key(body: Password, db: DB, user: Member):
    if not verify_password(body.password, user.password_hash):
        raise HTTPException(403, 'Неверный пароль')
    await db.scalar(select(User.id).where(User.id == user.id).with_for_update())
    row = await db.get(RecoveryKey, user.id)
    if not row:
        row = RecoveryKey(user_id=user.id)
        db.add(row)
    code = secrets.token_urlsafe(30)
    row.digest = hashlib.sha256(code.encode()).hexdigest()
    await db.commit()
    return {'code': code}


@router.post('/account/reset')
async def reset(body: Reset, db: DB):
    row = (await db.execute(select(User, RecoveryKey).join(RecoveryKey, RecoveryKey.user_id == User.id)
                            .where(User.email == body.email).with_for_update())).first()
    if not row or not row[1].digest or not hmac.compare_digest(
            row[1].digest, hashlib.sha256(body.code.strip().encode()).hexdigest()):
        raise HTTPException(400, 'Проверьте адрес и резервный код')
    if len(body.new_password.encode()) > 72:
        raise HTTPException(422, 'Пароль слишком длинный')
    row[0].password_hash = hash_password(body.new_password)
    row[1].digest = None
    row[1].revoked_before = time.time_ns()
    await db.commit()
    return {'ok': True}


@router.post('/account/delete')
async def remove_account(body: Password, db: DB, user: Member):
    if not verify_password(body.password, user.password_hash):
        raise HTTPException(403, 'Неверный пароль')
    await db.execute(delete(User).where(User.id == user.id))
    await db.commit()
    return {'ok': True}

