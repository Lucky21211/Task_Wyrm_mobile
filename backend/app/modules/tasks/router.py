from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.session import get_db_session
from app.dependencies.auth import get_current_user
from app.models.user import User
from app.models.task import TaskSortBy, TaskStatus
from app.schemas.task import TaskCreate, TaskListResponse, TaskRead, TaskSummaryRead, TaskUpdate
from app.modules.tasks.service import (
    create_task,
    delete_task,
    get_task_by_id,
    get_tasks_summary,
    list_tasks,
    update_task,
)

router = APIRouter()


@router.get('', response_model=TaskListResponse)
async def get_tasks(
    status_filter: TaskStatus | None = Query(default=None, alias='status'),
    search: str | None = Query(default=None),
    sort_by: TaskSortBy = Query(default=TaskSortBy.created_at_desc),
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: AsyncSession = Depends(get_db_session),
    current_user: User = Depends(get_current_user),
):
    return await list_tasks(
        db=db,
        user_id=current_user.id,
        status_filter=status_filter,
        search=search,
        sort_by=sort_by,
        limit=limit,
        offset=offset,
    )

@router.get('/summary', response_model=TaskSummaryRead)
async def get_tasks_summary_endpoint(
    db: AsyncSession = Depends(get_db_session),
    current_user: User = Depends(get_current_user),
):
    return await get_tasks_summary(db=db, user_id=current_user.id)

@router.get('/{task_id}', response_model=TaskRead)
async def get_task(
    task_id: str,
    db: AsyncSession = Depends(get_db_session),
    current_user: User = Depends(get_current_user),
):
    task = await get_task_by_id(db, task_id, current_user.id)
    if task is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail='Task not found')
    return task


@router.post('', response_model=TaskRead, status_code=status.HTTP_201_CREATED)
async def create_task_endpoint(
    payload: TaskCreate,
    db: AsyncSession = Depends(get_db_session),
    current_user: User = Depends(get_current_user),
):
    return await create_task(db, current_user.id, payload)


@router.patch('/{task_id}', response_model=TaskRead)
async def update_task_endpoint(
    task_id: str,
    payload: TaskUpdate,
    db: AsyncSession = Depends(get_db_session),
    current_user: User = Depends(get_current_user),
):
    task = await update_task(db, task_id, current_user.id, payload)
    if task is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail='Task not found')
    return task


@router.delete('/{task_id}', status_code=status.HTTP_204_NO_CONTENT)
async def delete_task_endpoint(
    task_id: str,
    db: AsyncSession = Depends(get_db_session),
    current_user: User = Depends(get_current_user),
):
    deleted = await delete_task(db, task_id, current_user.id)
    if not deleted:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail='Task not found')
    return None