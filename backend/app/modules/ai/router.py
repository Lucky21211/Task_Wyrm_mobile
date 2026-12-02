from fastapi import APIRouter, Depends

from app.dependencies.auth import get_or_create_current_user
from app.models.user import User
from app.modules.ai.service import expand_task, suggest_task
from app.schemas.ai import (
    ExpandTaskRequest,
    ExpandTaskResponse,
    TaskSuggestionRequest,
    TaskSuggestionResponse,
)

router = APIRouter()


@router.post('/suggest-task', response_model=TaskSuggestionResponse)
async def suggest_task_endpoint(
    payload: TaskSuggestionRequest,
    _: User = Depends(get_or_create_current_user),
) -> TaskSuggestionResponse:
    return await suggest_task(payload)


@router.post('/expand-task', response_model=ExpandTaskResponse)
async def expand_task_endpoint(
    payload: ExpandTaskRequest,
    _: User = Depends(get_or_create_current_user),
) -> ExpandTaskResponse:
    return await expand_task(payload)