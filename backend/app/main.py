import asyncio
from contextlib import asynccontextmanager, suppress

from app.modules.workspace.assessment import run_assessments
from pathlib import Path

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from app.api.router import api_router
from app.core.config import settings
from app.db.session import engine
from app.models.base import Base

from app.models.user import User
from app.models.task import Task


@asynccontextmanager
async def lifespan(app: FastAPI):
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    worker = asyncio.create_task(run_assessments())
    try:
        yield
    finally:
        worker.cancel()
        with suppress(asyncio.CancelledError):
            await worker


app = FastAPI(lifespan=lifespan)

app.include_router(api_router, prefix=settings.api_v1_prefix)

web_build = Path(__file__).resolve().parents[2] / 'task_tracker' / 'build' / 'web'
if (web_build / 'index.html').is_file():
    app.mount('/', StaticFiles(directory=web_build, html=True), name='web')
