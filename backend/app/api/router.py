from fastapi import APIRouter

from app.modules.ai.router import router as ai_router
from app.modules.challenges.router import router as challenges_router
from app.modules.friends.router import router as friends_router
from app.modules.health.router import router as health_router
from app.modules.tasks.router import router as tasks_router
from app.modules.users.router import router as users_router

from app.modules.workspace.router import router as workspace_router
from app.modules.workspace.chat import router as chat_router
from app.modules.workspace.social import router as teams_router
from app.modules.workspace.account import router as account_router

api_router = APIRouter()
api_router.include_router(teams_router, prefix='/workspace', tags=['teams'])
api_router.include_router(account_router, prefix='/workspace', tags=['account'])
api_router.include_router(workspace_router, prefix='/workspace', tags=['workspace'])
api_router.include_router(chat_router, prefix='/workspace', tags=['assistant'])
api_router.include_router(health_router, tags=["health"])
api_router.include_router(users_router, prefix="/users", tags=["users"])
api_router.include_router(tasks_router, prefix="/tasks", tags=["tasks"])
api_router.include_router(friends_router, prefix="/friends", tags=["friends"])
api_router.include_router(challenges_router, prefix="/challenges", tags=["challenges"])
api_router.include_router(ai_router, prefix="/ai", tags=["ai"])
