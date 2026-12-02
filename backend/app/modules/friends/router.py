from __future__ import annotations

from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.session import get_db_session
from app.dependencies.auth import get_current_user
from app.models.friendship import Friendship
from app.models.task import Task, TaskStatus
from app.models.user import User
from app.models.cloud import CompanionProfile
from app.schemas.friend import AddFriendRequest, FriendResponse

router = APIRouter()


def _normalize_name(user: User) -> str:
    if user.display_name and user.display_name.strip():
        return user.display_name.strip()
    if user.email and user.email.strip():
        return user.email.strip().split('@')[0]
    return 'User'


def _calculate_level(completed_tasks: int) -> int:
    return 1 + (completed_tasks // 5)


def _calculate_points(completed_tasks: int, streak_days: int) -> int:
    return completed_tasks * 100 + streak_days * 20


def _calculate_streak_days(tasks: list[Task]) -> int:
    completed_dates = set()

    for task in tasks:
        if task.status != TaskStatus.done:
            continue
        if not task.completed_at:
            continue

        completed_at = task.completed_at
        if completed_at.tzinfo is None:
            completed_at = completed_at.replace(tzinfo=timezone.utc)

        completed_dates.add(completed_at.date())

    if not completed_dates:
        return 0

    today = datetime.now(timezone.utc).date()
    streak = 0
    current_day = today

    while current_day in completed_dates:
        streak += 1
        current_day -= timedelta(days=1)

    return streak


async def _build_friend_response(
    db: AsyncSession,
    friend_user: User,
) -> FriendResponse:
    profile = await db.get(CompanionProfile, friend_user.id)
    if not profile or not profile.settings.get('share_stats', False):
        return FriendResponse(id=friend_user.id, name=_normalize_name(friend_user), email=friend_user.email,
                              points=0, completed_tasks=0, level=1, streak_days=0)
    tasks = list(
        await db.scalars(
            select(Task).where(Task.user_id == friend_user.id)
        )
    )

    completed_tasks = sum(1 for task in tasks if task.status == TaskStatus.done)
    streak_days = _calculate_streak_days(tasks)
    points = _calculate_points(completed_tasks, streak_days)
    level = _calculate_level(completed_tasks)

    return FriendResponse(
        id=str(friend_user.id),
        name=_normalize_name(friend_user),
        email=friend_user.email,
        points=points,
        completed_tasks=completed_tasks,
        level=level,
        streak_days=streak_days,
    )


@router.get('', response_model=list[FriendResponse])
async def get_friends(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db_session),
):
    friendship_rows = list(
        await db.scalars(
            select(Friendship).where(Friendship.user_id == current_user.id)
        )
    )

    friend_ids = [row.friend_id for row in friendship_rows]

    if not friend_ids:
        return []

    friends = list(
        await db.scalars(
            select(User).where(User.id.in_(friend_ids))
        )
    )

    result: list[FriendResponse] = []
    for friend in friends:
        result.append(await _build_friend_response(db, friend))

    result.sort(key=lambda item: item.points, reverse=True)
    return result


@router.get('/leaderboard', response_model=list[FriendResponse])
async def get_leaderboard(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db_session),
):
    friendship_rows = list(
        await db.scalars(
            select(Friendship).where(Friendship.user_id == current_user.id)
        )
    )

    friend_ids = [row.friend_id for row in friendship_rows]

    if not friend_ids:
        return []

    friends = list(
        await db.scalars(
            select(User).where(User.id.in_(friend_ids))
        )
    )

    result: list[FriendResponse] = []
    for friend in friends:
        result.append(await _build_friend_response(db, friend))

    result.sort(key=lambda item: item.points, reverse=True)
    return result


@router.get('/{friend_id}', response_model=FriendResponse)
async def get_friend(
    friend_id: str,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db_session),
):
    friendship = await db.scalar(
        select(Friendship).where(
            Friendship.user_id == current_user.id,
            Friendship.friend_id == friend_id,
        )
    )
    if not friendship:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail='Друг не найден',
        )

    friend = await db.scalar(
        select(User).where(User.id == friend_id)
    )
    if not friend:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail='Пользователь не найден',
        )

    return await _build_friend_response(db, friend)


@router.post('', response_model=FriendResponse, status_code=status.HTTP_201_CREATED)
async def add_friend(
    payload: AddFriendRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db_session),
):
    if not current_user.email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail='У текущего пользователя не заполнен email',
        )

    if payload.email.lower() == current_user.email.lower():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail='Нельзя добавить самого себя',
        )

    friend_user = await db.scalar(
        select(User).where(User.email == payload.email)
    )
    if not friend_user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail='Пользователь с таким email не найден',
        )

    existing = await db.scalar(
        select(Friendship).where(
            Friendship.user_id == current_user.id,
            Friendship.friend_id == friend_user.id,
        )
    )
    if existing:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail='Этот пользователь уже у тебя в друзьях',
        )

    db.add(
        Friendship(
            user_id=str(current_user.id),
            friend_id=str(friend_user.id),
        )
    )
    db.add(
        Friendship(
            user_id=str(friend_user.id),
            friend_id=str(current_user.id),
        )
    )

    await db.commit()

    return await _build_friend_response(db, friend_user)
