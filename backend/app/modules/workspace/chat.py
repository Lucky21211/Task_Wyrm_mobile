import json
from datetime import date, datetime, timezone
from typing import Literal
from uuid import UUID

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field, ValidationError
from sqlalchemy import select

from app.core.config import settings
from app.models.cloud import DailyChatUsage
from app.models.user import User
from app.modules.ai.provider import DeepSeekProvider
from app.modules.workspace.router import DB, Member, own_quest, snapshot

router = APIRouter()


class Turn(BaseModel):
    role: Literal['user', 'assistant']
    text: str = Field(min_length=1, max_length=2000)


class ChatInput(BaseModel):
    message: str = Field(min_length=1, max_length=1000)
    history: list[Turn] = Field(default_factory=list, max_length=12)
    quest_id: UUID | None = None
    task_id: UUID | None = None


class Step(BaseModel):
    title: str = Field(min_length=1, max_length=180)
    minutes: int = Field(default=10, ge=1, le=240)


class Reply(BaseModel):
    text: str = Field(min_length=1, max_length=1400)
    steps: list[Step] = Field(default_factory=list, max_length=5)
    moves: list['Reschedule'] = Field(default_factory=list, max_length=5)


class Reschedule(BaseModel):
    id: UUID
    plan_on: date


Reply.model_rebuild()


@router.post('/chat', response_model=Reply)
async def chat(body: ChatInput, db: DB, user: Member):
    if body.quest_id:
        await own_quest(db, user.id, str(body.quest_id))
    workspace = await snapshot(db, user)
    fields = workspace['profile']
    tasks = workspace['tasks']
    chosen = next((t for t in tasks if t['id'] == str(body.task_id)), None)
    if body.task_id and not chosen:
        raise HTTPException(404, 'Задача не найдена')
    from zoneinfo import ZoneInfo
    today = datetime.now(ZoneInfo(fields['timezone'])).date()
    relevant = [t for t in tasks if (t['quest_id'] == str(body.quest_id) if body.quest_id
                                     else t['plan_on'] == today)]
    context = dict(
        quest=next((q['title'] for q in workspace['quests'] if q['id'] == str(body.quest_id)), None),
        task={k: chosen[k] for k in ('title', 'description', 'focus_note', 'status', 'difficulty', 'reason')} if chosen else None,
        steps=[{k: t[k] for k in ('id', 'title', 'minutes', 'status', 'plan_on')} for t in relevant[:20]],
        today=today.isoformat(),
        memories=fields['memories'], tone=fields['tone'], available=fields['focus_minutes'],
        planning_time=fields['planning_time'],
    )
    if settings.ai_provider == 'mock':
        return Reply(text='Локальный режим. Можно начать с одного короткого шага и уточнить его перед сохранением.',
                     steps=[Step(title=f"Начать: {(chosen or {}).get('title') or body.message[:75]}", minutes=5)])
    if settings.ai_provider != 'deepseek':
        raise HTTPException(503, 'Диалоговый провайдер не настроен')
    # Reserve the daily allowance before making the external request, including concurrent requests.
    await db.scalar(select(User.id).where(User.id == user.id).with_for_update())
    key = (user.id, datetime.now(timezone.utc).date())
    usage = await db.get(DailyChatUsage, key)
    if usage is None:
        usage = DailyChatUsage(user_id=user.id, day=key[1], calls=0)
        db.add(usage)
    if usage.calls >= 30:
        raise HTTPException(429, 'Сегодня использованы все 30 сообщений. Сохранённые планы доступны.')
    usage.calls += 1
    await db.commit()
    prompt = json.dumps(dict(context=context, conversation=[t.model_dump() for t in body.history],
                             message=body.message), ensure_ascii=False, default=str)
    try:
        data = await DeepSeekProvider().chat_json(
            system_prompt=(
                'Ты дружелюбный дракон-помощник в Questify. Говори по-русски с учётом контекста и уточнений. '
                'Если пользователь уточняет время или ограничения, пересмотри предыдущий план с учётом уточнения. '
                'Когда пользователь спрашивает, как начать, предложи один выполнимый первый шаг. '
                'Ответь на вопрос по существу. Если просят план, предложи до пяти небольших конкретных шагов. '
                'Если нужен только ответ или уточнение, steps пустой. Не заявляй, что уже что-то сохранил. '
                'Для явной просьбы перенести сроки верни moves только для существующих id из контекста; '
                'для остальных ответов moves пустой. Формат JSON: {"text":"ответ","steps":[{"title":"шаг","minutes":10}],'
                '"moves":[{"id":"UUID","plan_on":"YYYY-MM-DD"}]}.'),
            user_prompt=prompt, max_tokens=650)
        reply = Reply.model_validate(data)
        allowed = {t['id'] for t in relevant}
        reply.moves = [m for m in reply.moves if str(m.id) in allowed]
        return reply
    except (HTTPException, ValidationError):
        raise HTTPException(503, 'Помощник сейчас недоступен. Сообщение сохранено, можно повторить позже.')

