"""Assess saved tasks without blocking creation or losing jobs across restarts."""
import asyncio
import logging
from datetime import datetime, timedelta, timezone
from uuid import uuid4

from sqlalchemy import select, update

from app.db.session import SessionLocal
from app.models.cloud import TaskAssessment
from app.modules.ai.service import expand_task
from app.schemas.ai import ExpandTaskRequest

log = logging.getLogger(__name__)
REWARDS = {1: 20, 2: 40, 3: 70}


async def queue_assessment(db, task, *, previous=None):
    row = await db.get(TaskAssessment, task.id, with_for_update=True)
    if row is None:
        row = TaskAssessment(task_id=task.id)
        db.add(row)
    row.revision = str(uuid4())
    row.prompt = (task.title + '\n' + (task.description or '')).strip()[:1000]
    row.attempts = 0
    row.difficulty = previous.difficulty if previous else None
    row.reason = previous.reason if previous else ''
    row.next_attempt = None if row.difficulty else datetime.now(timezone.utc)


async def process_next():
    now = datetime.now(timezone.utc)
    async with SessionLocal.begin() as db:
        job = await db.scalar(select(TaskAssessment)
            .where(TaskAssessment.next_attempt <= now)
            .order_by(TaskAssessment.next_attempt).limit(1).with_for_update(skip_locked=True))
        if job is None:
            return False
        job.revision = str(uuid4())
        job.next_attempt = now + timedelta(minutes=3)
        job.attempts += 1
        task_id, revision, prompt, attempts = job.task_id, job.revision, job.prompt, job.attempts
    try:
        result = await expand_task(ExpandTaskRequest(text=prompt))
        if result.difficulty not in REWARDS:
            raise ValueError('Invalid assessment')
        values = dict(difficulty=result.difficulty, reason=result.reason[:500], next_attempt=None)
    except Exception:
        # The durable job remains pending if the provider is temporarily unavailable.
        delay = min(3600, 15 * 2 ** min(attempts, 8))
        values = dict(next_attempt=datetime.now(timezone.utc) + timedelta(seconds=delay))
        log.warning('Task assessment deferred (attempt %s)', attempts)
    async with SessionLocal.begin() as db:
        await db.execute(update(TaskAssessment).where(TaskAssessment.task_id == task_id,
            TaskAssessment.revision == revision).values(**values))
    return True


async def run_assessments():
    while True:
        try:
            if await process_next():
                continue
        except Exception:
            log.exception('Could not process assessment queue')
        await asyncio.sleep(2)
