from app.modules.ai.provider import get_ai_provider
from app.schemas.ai import (
    ExpandTaskRequest,
    ExpandTaskResponse,
    TaskSuggestionRequest,
    TaskSuggestionResponse,
)


async def suggest_task(payload: TaskSuggestionRequest) -> TaskSuggestionResponse:
    provider = get_ai_provider()
    return await provider.suggest_task(payload)


async def expand_task(payload: ExpandTaskRequest) -> ExpandTaskResponse:
    provider = get_ai_provider()
    return await provider.expand_task(payload)