from __future__ import annotations

from sqlalchemy import case, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.task import Task, TaskSortBy, TaskStatus
from app.modules.workspace.assessment import queue_assessment
from app.schemas.task import TaskCreate, TaskUpdate


async def list_tasks(
    db: AsyncSession,
    user_id: str,
    status_filter: TaskStatus | None = None,
    search: str | None = None,
    sort_by: TaskSortBy = TaskSortBy.created_at_desc,
    limit: int = 20,
    offset: int = 0,
):
    base_query = select(Task).where(Task.user_id == user_id)
    count_query = select(func.count()).select_from(Task).where(Task.user_id == user_id)

    if status_filter is not None:
        base_query = base_query.where(Task.status == status_filter)
        count_query = count_query.where(Task.status == status_filter)

    if search:
        search_value = f"%{search.strip()}%"
        search_condition = or_(
            Task.title.ilike(search_value),
            Task.description.ilike(search_value),
        )
        base_query = base_query.where(search_condition)
        count_query = count_query.where(search_condition)
    
    priority_order = case(
        (Task.priority == 'low', 1),
        (Task.priority == 'medium', 2),
        (Task.priority == 'high', 3),
        else_=0,
    )

    if sort_by == TaskSortBy.created_at_asc:
        base_query = base_query.order_by(Task.created_at.asc())
    elif sort_by == TaskSortBy.updated_at_desc:
        base_query = base_query.order_by(Task.updated_at.desc())
    elif sort_by == TaskSortBy.updated_at_asc:
        base_query = base_query.order_by(Task.updated_at.asc())
    elif sort_by == TaskSortBy.priority_desc:
        base_query = base_query.order_by(priority_order.desc(), Task.created_at.desc())
    elif sort_by == TaskSortBy.priority_asc:
        base_query = base_query.order_by(priority_order.asc(), Task.created_at.desc())
    else:
        base_query = base_query.order_by(Task.created_at.desc())

    base_query = base_query.limit(limit).offset(offset)

    result = await db.execute(base_query)
    tasks = result.scalars().all()

    total_result = await db.execute(count_query)
    total = total_result.scalar_one()

    return {
        "items": tasks,
        "meta": {
            "total": total,
            "limit": limit,
            "offset": offset,
        },
    }

async def get_tasks_summary(db: AsyncSession, user_id: str) -> dict:
    query = select(
        func.count().label('total'),
        func.sum(case((Task.status == TaskStatus.todo, 1), else_=0)).label('todo'),
        func.sum(case((Task.status == TaskStatus.in_progress, 1), else_=0)).label('in_progress'),
        func.sum(case((Task.status == TaskStatus.done, 1), else_=0)).label('done'),
    ).where(Task.user_id == user_id)

    result = await db.execute(query)
    row = result.one()

    return {
        'todo': row.todo or 0,
        'in_progress': row.in_progress or 0,
        'done': row.done or 0,
        'total': row.total or 0,
    }

async def get_task_by_id(db: AsyncSession, task_id: str, user_id: str) -> Task | None:
    result = await db.execute(
        select(Task).where(Task.id == task_id, Task.user_id == user_id)
    )
    return result.scalar_one_or_none()


async def create_task(db: AsyncSession, user_id: str, payload: TaskCreate) -> Task:
    task = Task(user_id=user_id, **payload.model_dump())
    db.add(task)
    await db.flush()
    await queue_assessment(db, task)
    await db.commit()
    await db.refresh(task)
    return task


async def update_task(
    db: AsyncSession,
    task_id: str,
    user_id: str,
    payload: TaskUpdate,
) -> Task | None:
    task = await get_task_by_id(db, task_id, user_id)
    if task is None:
        return None

    update_data = payload.model_dump(exclude_unset=True)

    reassess = task.status != TaskStatus.done and any(
        k in update_data and update_data[k] != getattr(task, k) for k in ('title', 'description'))
    new_status = update_data.get('status')
    if new_status is not None and new_status != task.status:
        if new_status == TaskStatus.done:
            update_data['completed_at'] = func.now()
        else:
            update_data['completed_at'] = None

    for field, value in update_data.items():
        setattr(task, field, value)
    if reassess:
        await queue_assessment(db, task)

    await db.commit()
    await db.refresh(task)
    return task


async def delete_task(db: AsyncSession, task_id: str, user_id: str) -> bool:
    task = await get_task_by_id(db, task_id, user_id)
    if task is None:
        return False

    await db.delete(task)
    await db.commit()
    return True