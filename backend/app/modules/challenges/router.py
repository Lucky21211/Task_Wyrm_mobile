from __future__ import annotations

from datetime import datetime, timedelta

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.session import get_db_session
from app.dependencies.auth import get_current_user
from app.models.friendship import Friendship
from app.models.task import Task, TaskStatus
from app.models.user import User
from app.models.cloud import CompanionProfile, TaskAssessment
from app.modules.workspace.assessment import REWARDS
from app.modules.workspace.router import XP
from app.schemas.challenge import ChallengeResponse

router = APIRouter()


async def _get_network_users(
    current_user: User,
    db: AsyncSession,
) -> list[User]:
    friendship_rows = list(
        await db.scalars(
            select(Friendship).where(Friendship.user_id == current_user.id)
        )
    )

    friend_ids = [row.friend_id for row in friendship_rows]

    users = [current_user]

    if friend_ids:
        friends = list(
            await db.scalars(
                select(User).where(User.id.in_(friend_ids))
            )
        )
        users.extend(friends)

    return users


@router.get('', response_model=list[ChallengeResponse])
async def get_challenges(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db_session),
):
    network = await _get_network_users(current_user, db)
    profiles = {row.user_id: row.settings for row in await db.scalars(
        select(CompanionProfile).where(CompanionProfile.user_id.in_([u.id for u in network])))}
    users = [u for u in network if u.id == current_user.id or profiles.get(u.id, {}).get('share_stats')]
    from zoneinfo import ZoneInfo
    zone = ZoneInfo(profiles.get(current_user.id, {}).get('timezone', 'Europe/Moscow'))
    today = datetime.now(zone).date()
    monday = today - timedelta(days=today.weekday())
    scores = {u.id: {'weekly_tasks': 0, 'weekly_xp': 0, 'days': set()} for u in users}
    rows = await db.execute(select(Task.user_id, Task.completed_at, Task.priority, TaskAssessment.task_id,
        TaskAssessment.difficulty).outerjoin(TaskAssessment, TaskAssessment.task_id == Task.id)
        .where(Task.user_id.in_(scores), Task.status == TaskStatus.done, Task.completed_at.is_not(None)))
    for uid, completed_at, priority, assessment_id, difficulty in rows:
        day = completed_at.astimezone(zone).date()
        scores[uid]['days'].add(day)
        if monday <= day <= today:
            scores[uid]['weekly_tasks'] += 1
            scores[uid]['weekly_xp'] += REWARDS.get(difficulty, 0) if assessment_id else XP[priority.value]
    for score in scores.values():
        day = today
        streak = 0
        while day in score['days']:
            streak += 1
            day -= timedelta(days=1)
        score['streak'] = streak
    result = []
    for key, title, goal in [('weekly_tasks', 'Неделя фокуса', 10), ('weekly_xp', 'Гонка за XP', 0),
                              ('streak', 'Серия без пропусков', 7)]:
        standings = sorted([dict(id=u.id, name=u.display_name or 'Путешественник', score=scores[u.id][key])
                            for u in users], key=lambda s: (-s['score'], s['name'], s['id']))
        value = scores[current_user.id][key]
        rank = 1 + sum(s['score'] > value for s in standings)
        target = goal or max(standings[0]['score'], 1)
        result.append(ChallengeResponse(id=key, kind=key, title=title,
            subtitle='Ежедневная активность' if key == 'streak' else f'{monday:%d.%m} – {monday + timedelta(days=6):%d.%m}',
            status=f'Место: {rank}' if len(users)>1 else 'Пока один участник',
            progress=min(1, value/target), participants=len(users), goal=target, standings=standings))
    return result
