from datetime import datetime, timedelta, timezone
from uuid import NAMESPACE_URL, uuid5
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.session import get_db_session
from app.dependencies.auth import get_current_user
from app.models.cloud import AppliedChange, CompanionProfile, Quest, QuestMember, TaskPlan, TaskRoutine
from app.models.cloud import ChecklistItem, TaskAssessment
from app.modules.workspace.assessment import queue_assessment, REWARDS
from app.models.friendship import Friendship
from app.models.task import Task, TaskPriority, TaskStatus
from app.models.user import User
from app.modules.workspace.schemas import Change, ProfileFields, TaskEdit

router = APIRouter()
DB = Annotated[AsyncSession, Depends(get_db_session)]
Member = Annotated[User, Depends(get_current_user)]
XP = {'low': 20, 'medium': 40, 'high': 70}


async def profile_data(db: AsyncSession, user: User) -> dict:
    profile = await db.get(CompanionProfile, user.id)
    fields = ProfileFields().model_dump(mode='json')
    fields['name'] = user.display_name or 'Путешественник'
    if profile:
        fields.update(profile.settings)
    return fields


async def snapshot(db: AsyncSession, user: User) -> dict:
    fields = await profile_data(db, user)
    joined = select(QuestMember.quest_id).where(QuestMember.user_id == user.id, QuestMember.status == 'accepted')
    quests = (await db.scalars(select(Quest).where(or_(Quest.user_id == user.id, Quest.id.in_(joined))).order_by(Quest.created_at))).all()
    rows = (await db.execute(select(Task, TaskPlan, TaskRoutine, TaskAssessment).outerjoin(TaskPlan, TaskPlan.task_id == Task.id)
                             .outerjoin(TaskRoutine, TaskRoutine.task_id == Task.id)
                             .outerjoin(TaskAssessment, TaskAssessment.task_id == Task.id)
                             .where(Task.user_id == user.id).order_by(Task.created_at))).all()
    checklists = {}
    items = await db.scalars(select(ChecklistItem).join(Task).where(Task.user_id == user.id)
                             .order_by(ChecklistItem.position, ChecklistItem.id))
    for item in items:
        checklists.setdefault(item.task_id, []).append(dict(id=item.id, title=item.title,
                                                          done=item.done, position=item.position))
    tasks = []
    for task, plan, routine, assessment in rows:
        # A legacy deadline served as the planned day. An explicitly cleared day stays empty.
        tasks.append(dict(id=task.id, checklist=checklists.get(task.id, []), title=task.title, description=task.description or '',
                          assessment=('legacy' if assessment is None else 'ready' if assessment.difficulty
                                      else 'retry' if assessment.attempts > 1 else 'pending'),
                          reason=assessment.reason if assessment else '',
                          difficulty=assessment.difficulty if assessment else None,
                          reward_xp=REWARDS.get(assessment.difficulty, 0) if assessment else XP[task.priority.value],
                          status=task.status.value, priority=task.priority.value, due_date=task.due_date,
                          completed_at=task.completed_at, created_at=task.created_at,
                          plan_on=plan.plan_on if plan else legacy_day(task, fields['timezone']),
                          quest_id=plan.quest_id if plan else None, minutes=plan.minutes if plan else 15,
                          position=plan.position if plan else 0, focus_note=plan.focus_note if plan else '',
                          weekdays=routine.weekdays if routine else [], reminder=routine.reminder if routine else None))
    return dict(user_id=user.id, email=user.email, profile=fields, tasks=tasks,
                quests=[dict(id=q.id, title=q.title, owner_id=q.user_id, created_at=q.created_at) for q in quests])


def legacy_day(task: Task, zone: str):
    from zoneinfo import ZoneInfo
    return task.due_date.astimezone(ZoneInfo(zone)).date() if task.due_date else None


@router.get('')
async def get_workspace(db: DB, user: Member):
    return await snapshot(db, user)


async def own_quest(db: AsyncSession, user_id: str, quest_id: str):
    quest = await db.get(Quest, quest_id)
    membership = await db.get(QuestMember, (quest_id, user_id)) if quest and quest.user_id != user_id else None
    if not quest or (quest.user_id != user_id and (not membership or membership.status != 'accepted')):
        raise HTTPException(404, 'Квест не найден')
    return quest


async def update_task(db: AsyncSession, user: User, edit: TaskEdit, zone: str):
    task_id = str(edit.id)
    task = await db.get(Task, task_id)
    if edit.create:
        if task:
            raise HTTPException(409, 'Такой шаг уже существует')
        task = Task(id=task_id, user_id=user.id, title=edit.title, priority=TaskPriority.low, status=TaskStatus.todo)
        db.add(task)
    elif not task or task.user_id != user.id:
        raise HTTPException(404, 'Задача не найдена')
    plan = None if edit.create else await db.get(TaskPlan, task_id)
    initial_day = legacy_day(task, zone)
    if edit.quest_id is not None:
        await own_quest(db, user.id, str(edit.quest_id))
    updated = edit.model_dump(exclude_unset=True)
    reassess = edit.create or (task.status != TaskStatus.done and any(
        key in updated and updated[key] != getattr(task, key) for key in ('title', 'description')))
    for key in ('title', 'description', 'priority', 'due_date'):
        if key in updated:
            setattr(task, key, updated[key])
    became_done = edit.status == TaskStatus.done and task.status != TaskStatus.done
    if 'status' in updated and edit.status != task.status:
        task.status = edit.status
        task.completed_at = datetime.now(timezone.utc) if edit.status == TaskStatus.done else None
    await db.flush()
    for step in edit.checklist:
        await db.merge(ChecklistItem(task_id=task_id, id=str(step.id), title=step.title,
                                     position=step.position, done=step.done))
    if reassess:
        await queue_assessment(db, task)
    if plan is None:
        plan = TaskPlan(task_id=task_id, plan_on=initial_day)
        db.add(plan)
    for key in ('minutes', 'position', 'focus_note', 'plan_on', 'quest_id'):
        if key in updated:
            value = updated[key]
            setattr(plan, key, str(value) if key == 'quest_id' and value else value)
    routine = await db.get(TaskRoutine, task_id)
    if 'weekdays' in updated or 'reminder' in updated:
        if not routine:
            routine = TaskRoutine(task_id=task_id, weekdays=[], original_day=plan.plan_on)
            db.add(routine)
        if 'weekdays' in updated:
            routine.weekdays = sorted(set(edit.weekdays))
            if routine.weekdays and not routine.original_day:
                routine.original_day = plan.plan_on
        if 'reminder' in updated:
            routine.reminder = edit.reminder
    if became_done and routine and routine.weekdays:
        from zoneinfo import ZoneInfo
        anchor = routine.original_day or plan.plan_on or datetime.now(ZoneInfo(zone)).date()
        next_day = next(anchor + timedelta(days=d) for d in range(1, 8)
                        if (anchor + timedelta(days=d)).isoweekday() in routine.weekdays)
        next_id = str(uuid5(NAMESPACE_URL, f'questify:repeat:{task_id}'))
        if not await db.get(Task, next_id):
            next_task = Task(id=next_id, user_id=task.user_id, title=task.title, description=task.description,
                        priority=task.priority, status=TaskStatus.todo)
            db.add(next_task)
            await db.flush()
            for step in await db.scalars(select(ChecklistItem).where(ChecklistItem.task_id == task_id)):
                db.add(ChecklistItem(task_id=next_id, id=step.id, title=step.title, position=step.position, done=False))
            await queue_assessment(db, next_task, previous=await db.get(TaskAssessment, task_id))
            db.add(TaskPlan(task_id=next_id, quest_id=plan.quest_id, plan_on=next_day,
                            minutes=plan.minutes, position=plan.position))
            db.add(TaskRoutine(task_id=next_id, weekdays=routine.weekdays, reminder=routine.reminder, original_day=next_day))


@router.post('/changes')
async def apply_change(body: Change, db: DB, user: Member):
    # Serialize a member's offline or concurrent edits and commit the receipt together with the data.
    await db.scalar(select(User.id).where(User.id == user.id).with_for_update())
    key = (user.id, str(body.id))
    if await db.get(AppliedChange, key):
        return {'applied': True}
    for item in body.quests:
        quest = await db.get(Quest, str(item.id))
        if quest and quest.user_id != user.id:
            raise HTTPException(404, 'Квест не найден')
        if quest:
            quest.title = item.title
        else:
            db.add(Quest(id=str(item.id), user_id=user.id, title=item.title))
    await db.flush()
    profile = await profile_data(db, user)
    for task in body.tasks:
        await update_task(db, user, task, profile['timezone'])
    for task_id in body.remove_tasks:
        task = await db.get(Task, str(task_id))
        if task and task.user_id == user.id:
            await db.delete(task)
    if body.profile:
        changes = body.profile.model_dump(mode='json', exclude_unset=True)
        if changes.get('pinned_quest'):
            await own_quest(db, user.id, changes['pinned_quest'])
        if changes.get('main_task'):
            task = await db.get(Task, changes['main_task'])
            if not task or task.user_id != user.id:
                raise HTTPException(404, 'Задача не найдена')
        profile.update(changes)
        row = await db.get(CompanionProfile, user.id)
        if row is None:
            row = CompanionProfile(user_id=user.id)
            db.add(row)
        row.settings = profile
        if 'name' in changes:
            user.display_name = changes['name']
    db.add(AppliedChange(user_id=key[0], change_id=key[1]))
    await db.commit()
    return {'applied': True}


@router.get('/profiles/{member_id}')
async def shared_profile(member_id: str, db: DB, user: Member):
    if member_id != user.id:
        friend = await db.scalar(select(Friendship.id).where(
            Friendship.user_id == member_id, Friendship.friend_id == user.id))
        if not friend:
            raise HTTPException(404, 'Профиль не найден')
    target = await db.get(User, member_id)
    if not target:
        raise HTTPException(404, 'Профиль не найден')
    state = await snapshot(db, target)
    profile = state['profile']
    done = [t for t in state['tasks'] if t['status'] == 'done']
    result = {k: profile[k] for k in ('name', 'bio', 'cover', 'avatar', 'dragon_name')}
    if profile['share_stats']:
        result.update(completed=len(done), xp=sum(t['reward_xp'] for t in done))
    if profile['share_badges']:
        result['badges'] = profile['badges']
    if profile['share_goal']:
        result['goal'] = next((q['title'] for q in state['quests'] if q['id'] == profile['pinned_quest']), None)
    return result

