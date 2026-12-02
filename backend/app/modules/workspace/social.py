from uuid import UUID

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from sqlalchemy import select

from app.models.cloud import Quest, QuestMember, TaskPlan
from app.models.friendship import Friendship
from app.models.task import Task, TaskStatus
from app.models.user import User
from app.modules.workspace.router import DB, Member, own_quest

router = APIRouter()


class Assignment(BaseModel):
    task_id: UUID
    member_id: UUID


@router.get('/invitations')
async def invitations(db: DB, user: Member):
    rows = (await db.execute(select(Quest, User.display_name).join(QuestMember, QuestMember.quest_id == Quest.id)
                             .join(User, User.id == Quest.user_id)
                             .where(QuestMember.user_id == user.id, QuestMember.status == 'invited'))).all()
    return [dict(id=q.id, title=q.title, owner=name) for q, name in rows]


@router.post('/teams/{quest_id}/invites/{member_id}')
async def invite(quest_id: str, member_id: str, db: DB, user: Member):
    quest = await db.scalar(select(Quest).where(Quest.id == quest_id, Quest.user_id == user.id).with_for_update())
    if not quest:
        raise HTTPException(404, 'Квест не найден')
    if not await db.scalar(select(Friendship.id).where(Friendship.user_id == user.id, Friendship.friend_id == member_id)):
        raise HTTPException(400, 'Выберите пользователя из списка друзей')
    if not await db.get(QuestMember, (quest_id, member_id)):
        db.add(QuestMember(quest_id=quest_id, user_id=member_id))
    await db.commit()
    return {'sent': True}


@router.post('/teams/{quest_id}/respond/{decision}')
async def respond(quest_id: str, decision: str, db: DB, user: Member):
    row = await db.get(QuestMember, (quest_id, user.id), with_for_update=True)
    if not row or row.status != 'invited' or decision not in ('accept', 'decline'):
        raise HTTPException(404, 'Приглашение недоступно')
    if decision == 'accept':
        row.status = 'accepted'
    else:
        await db.delete(row)
    await db.commit()
    return {'ok': True}


@router.get('/teams/{quest_id}')
async def board(quest_id: str, db: DB, user: Member):
    q = await own_quest(db, user.id, quest_id)
    owner = await db.get(User, q.user_id)
    rows = (await db.execute(select(QuestMember, User).join(User, QuestMember.user_id == User.id)
                             .where(QuestMember.quest_id == q.id))).all()
    members = [dict(id=q.user_id, name=owner.display_name, status='owner')]
    members.extend(dict(id=u.id, name=u.display_name, status=m.status) for m, u in rows)
    steps = (await db.scalars(select(Task).join(TaskPlan, TaskPlan.task_id == Task.id)
                              .where(TaskPlan.quest_id == q.id).order_by(TaskPlan.position, Task.created_at))).all()
    return dict(members=members, steps=[dict(id=t.id, title=t.title, status=t.status.value,
                                            assignee=t.user_id) for t in steps])


@router.post('/teams/{quest_id}/assign')
async def assign(quest_id: str, body: Assignment, db: DB, user: Member):
    q = await own_quest(db, user.id, quest_id)
    member_id = str(body.member_id)
    await own_quest(db, member_id, quest_id)
    task = await db.scalar(select(Task).join(TaskPlan, Task.id == TaskPlan.task_id)
                           .where(TaskPlan.quest_id == q.id, Task.id == str(body.task_id)).with_for_update())
    if not task or (user.id != q.user_id and user.id != task.user_id):
        raise HTTPException(403, 'Назначение недоступно')
    if task.status == TaskStatus.done:
        raise HTTPException(409, 'Завершённый этап уже учтён у исполнителя')
    if task.user_id != member_id:
        task.user_id = member_id
        plan = await db.get(TaskPlan, task.id)
        plan.focus_note = ''
    await db.commit()
    return {'ok': True}

