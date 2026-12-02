from __future__ import annotations

import json
from abc import ABC, abstractmethod

import httpx
from fastapi import HTTPException, status

from app.core.config import settings
from app.schemas.ai import (
    ExpandTaskRequest,
    ExpandTaskResponse,
    TaskSuggestionRequest,
    TaskSuggestionResponse,
)


def _normalize_difficulty(value: object) -> int:
    if isinstance(value, int):
        if value <= 1:
            return 1
        if value == 2:
            return 2
        return 3

    raw = str(value or '').strip().lower()

    if not raw:
        return 2

    if raw in {'1', 'easy', 'low', 'легко'}:
        return 1
    if raw in {'2', 'medium', 'normal', 'middle', 'средне'}:
        return 2
    if raw in {'3', 'hard', 'high', 'сложно'}:
        return 3

    if 'easy' in raw or 'легк' in raw or 'simple' in raw:
        return 1
    if 'medium' in raw or 'normal' in raw or 'middle' in raw or 'сред' in raw:
        return 2
    if 'hard' in raw or 'слож' in raw or 'difficult' in raw:
        return 3

    parsed = None
    try:
        parsed = int(raw)
    except Exception:
        parsed = None

    if parsed is not None:
        if parsed <= 1:
            return 1
        if parsed == 2:
            return 2
        return 3

    return 2


def _xp_by_difficulty(difficulty: int) -> int:
    if difficulty == 1:
        return 20
    if difficulty == 3:
        return 70
    return 40


def _normalize_xp(value: object, difficulty: int) -> int:
    if isinstance(value, int) and value > 0:
        if value in {20, 40, 70}:
            return value

    raw = str(value or '').strip()
    digits = ''.join(ch for ch in raw if ch.isdigit())

    if digits:
      try:
          parsed = int(digits)
          if parsed in {20, 40, 70}:
              return parsed
      except Exception:
          pass

    return _xp_by_difficulty(difficulty)


def _build_reason(text: str, difficulty: int) -> str:
    if difficulty == 1:
        return 'Задача небольшая и её можно сделать за короткий промежуток времени.'
    if difficulty == 3:
        return 'Задача требует больше шагов, времени или концентрации, поэтому сложность выше.'
    return 'Задача средней сложности: нужен понятный план и немного времени на выполнение.'


def _guess_mock_difficulty(text: str) -> int:
    normalized = text.strip().lower()

    hard_markers = [
        'backend',
        'frontend',
        'api',
        'база данных',
        'postgres',
        'jwt',
        'рефактор',
        'архитект',
        'интеграц',
        'авторизац',
        'анимац',
    ]
    easy_markers = [
        'позвонить',
        'написать',
        'купить',
        'прочитать',
        'сходить',
        'проверить',
        'ответить',
    ]

    if any(marker in normalized for marker in hard_markers):
        return 3

    if any(marker in normalized for marker in easy_markers):
        return 1

    if len(normalized) > 120:
        return 3

    if len(normalized) < 35:
        return 1

    return 2


class AIProvider(ABC):
    @abstractmethod
    async def suggest_task(self, payload: TaskSuggestionRequest) -> TaskSuggestionResponse:
        raise NotImplementedError

    @abstractmethod
    async def expand_task(self, payload: ExpandTaskRequest) -> ExpandTaskResponse:
        raise NotImplementedError


class MockAIProvider(AIProvider):
    async def suggest_task(self, payload: TaskSuggestionRequest) -> TaskSuggestionResponse:
        title = f"Первый шаг: {payload.goal.strip()[:60]}"
        description = (
            "Разбей цель на маленькое действие на 20-30 минут и начни с него. "
            f"Контекст: {payload.context or 'не указан'}"
        )
        return TaskSuggestionResponse(
            title=title,
            description=description,
            priority='medium',
        )

    async def expand_task(self, payload: ExpandTaskRequest) -> ExpandTaskResponse:
        text = payload.text.strip()
        difficulty = _guess_mock_difficulty(text)
        xp = _xp_by_difficulty(difficulty)

        return ExpandTaskResponse(
            title=text[:80] if text else "Новая задача",
            description=f"Задача: {text}" if text else "Описание не указано",
            subtasks=[
                "Уточнить ожидаемый результат",
                "Разбить задачу на маленькие шаги",
                "Приступить к первому шагу",
            ],
            difficulty=difficulty,
            xp=xp,
            reason=_build_reason(text, difficulty),
        )


class DeepSeekProvider(AIProvider):
    async def suggest_task(self, payload: TaskSuggestionRequest) -> TaskSuggestionResponse:
        prompt = (
            "Помоги оформить задачу для трекера задач. "
            "Верни строго JSON вида: "
            '{"title":"...", "description":"...", "priority":"low|medium|high"}\n\n'
            f"Цель: {payload.goal}\n"
            f"Контекст: {payload.context or 'не указан'}"
        )

        data = await self.chat_json(
            system_prompt=(
                "Ты помощник для task tracker приложения. "
                "Отвечай строго JSON без пояснений. "
                "Отвечай на том же языке, что и пользователь. "
                "Если пользователь пишет по-русски — отвечай по-русски. "
                "Если пользователь пишет по-английски — отвечай по-английски."
            ),
            user_prompt=prompt,
            max_tokens=300,
        )

        title = str(data.get('title', '')).strip() or payload.goal.strip()[:80]
        description = str(data.get('description', '')).strip() or payload.goal.strip()
        priority = str(data.get('priority', 'medium')).strip().lower()

        if priority not in {'low', 'medium', 'high'}:
            priority = 'medium'

        return TaskSuggestionResponse(
            title=title,
            description=description,
            priority=priority,
        )

    async def expand_task(self, payload: ExpandTaskRequest) -> ExpandTaskResponse:
        prompt = (
            "Оформи пользовательскую мысль как нормальную задачу для task tracker.\n"
            "Верни строго JSON вида:\n"
            '{'
            '"title":"...",'
            '"description":"...",'
            '"subtasks":["...", "..."],'
            '"difficulty":1,'
            '"xp":20,'
            '"reason":"..."'
            '}\n\n'
            "Правила:\n"
            "- Оцени усилия и количество этапов. Срочность сама по себе не повышает сложность.\n"
            "- 1: знакомое одно действие; 2: несколько шагов или подготовка; 3: сложная многоэтапная работа.\n"
            "- difficulty только 1, 2 или 3\n"
            "- xp только 20, 40 или 70\n"
            "- difficulty=1 -> xp=20\n"
            "- difficulty=2 -> xp=40\n"
            "- difficulty=3 -> xp=70\n"
            "- title должен быть коротким и понятным\n"
            "- description — 1-3 предложения\n"
            "- subtasks — от 0 до 5 коротких шагов\n"
            "- reason — короткое объяснение, почему выбрана такая сложность\n\n"
            f"Текст задачи: {payload.text}"
        )

        data = await self.chat_json(
            system_prompt=(
                "Ты помогаешь пользователю формулировать задачи. "
                "Отвечай строго JSON без пояснений. "
                "Если во входном тексте есть русский язык — отвечай по-русски. "
                "Иначе отвечай на языке пользователя. "
                "Всегда возвращай поля title, description, subtasks, difficulty, xp, reason. "
                "difficulty может быть только 1, 2 или 3. "
                "xp может быть только 20, 40 или 70."
            ),
            user_prompt=prompt,
            max_tokens=700,
        )

        title = str(data.get('title', '')).strip() or payload.text.strip()[:80]
        description = str(data.get('description', '')).strip() or f"Задача: {payload.text.strip()}"
        subtasks_raw = data.get('subtasks', [])

        if not isinstance(subtasks_raw, list):
            subtasks_raw = []

        subtasks = [
            str(item).strip()
            for item in subtasks_raw
            if str(item).strip()
        ][:5]

        difficulty = _normalize_difficulty(data.get('difficulty'))
        xp = _normalize_xp(data.get('xp'), difficulty)
        reason = str(data.get('reason', '')).strip() or _build_reason(payload.text, difficulty)

        return ExpandTaskResponse(
            title=title,
            description=description,
            subtasks=subtasks,
            difficulty=difficulty,
            xp=xp,
            reason=reason,
        )

    async def chat_json(
        self,
        *,
        system_prompt: str,
        user_prompt: str,
        max_tokens: int,
    ) -> dict:
        if not settings.deepseek_api_key:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail='DeepSeek API key is not configured',
            )

        url = f"{settings.deepseek_base_url.rstrip('/')}/chat/completions"

        headers = {
            'Authorization': f'Bearer {settings.deepseek_api_key}',
            'Content-Type': 'application/json',
        }

        payload = {
            'model': settings.deepseek_model,
            'messages': [
                {'role': 'system', 'content': system_prompt},
                {'role': 'user', 'content': user_prompt},
            ],
            'temperature': 0.7,
            'max_tokens': max_tokens,
            'response_format': {'type': 'json_object'},
        }

        try:
            async with httpx.AsyncClient(timeout=30.0) as client:
                response = await client.post(url, headers=headers, json=payload)

            if response.status_code >= 400:
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail=f'DeepSeek API error: {response.text}',
                )

            response_data = response.json()
            content = response_data['choices'][0]['message']['content']

            if not content:
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail='DeepSeek returned empty content',
                )

            parsed = json.loads(content)

            if not isinstance(parsed, dict):
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail='DeepSeek returned invalid JSON object',
                )

            return parsed

        except HTTPException:
            raise
        except json.JSONDecodeError:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail='Failed to parse DeepSeek JSON response',
            )
        except Exception as e:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=f'AI provider request failed: {e}',
            )


class OpenAIProvider(AIProvider):
    async def suggest_task(self, payload: TaskSuggestionRequest) -> TaskSuggestionResponse:
        raise NotImplementedError('OpenAI provider is not implemented yet')

    async def expand_task(self, payload: ExpandTaskRequest) -> ExpandTaskResponse:
        raise NotImplementedError('OpenAI provider is not implemented yet')


def get_ai_provider() -> AIProvider:
    if settings.ai_provider == 'mock':
        return MockAIProvider()
    if settings.ai_provider == 'deepseek':
        return DeepSeekProvider()
    if settings.ai_provider == 'openai':
        return OpenAIProvider()
    return MockAIProvider()