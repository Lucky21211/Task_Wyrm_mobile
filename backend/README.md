# Tracker AI Backend (FastAPI)

Стартовый каркас backend для MVP трекера задач.

## Стек
- Python 3.12
- FastAPI
- Pydantic v2
- SQLAlchemy 2.0
- Alembic
- PostgreSQL 15+
- Firebase Authentication (проверка ID token на backend)
- Docker / Docker Compose

## Домены
- users
- tasks
- ai
- health

## Что уже есть
- версионирование API: `/api/v1`
- модульный монолит
- базовая async-конфигурация БД
- базовый `Firebase` auth dependency
- fallback-режим `mock` для локальной разработки
- задел под будущий переход на собственную JWT-аутентификацию через `AUTH_MODE`
- CRUD для задач
- `/users/me` и `/users/me` PATCH
- AIProvider abstraction + mock provider

## Структура
```text
app/
  api/
  core/
  db/
  dependencies/
  models/
  modules/
    ai/
    health/
    tasks/
    users/
  schemas/
alembic/
```

## Быстрый запуск без Docker
```bash
python -m venv .venv
source .venv/bin/activate  # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env
```

Потом настрой `DATABASE_URL` и при необходимости Firebase-переменные.

В проект уже включена initial migration. Применить её:
```bash
alembic upgrade head
```

Для следующих изменений можно генерировать новые миграции так:
```bash
alembic revision --autogenerate -m "add new feature"
```

Запуск:
```bash
uvicorn app.main:app --reload
```

Swagger:
- `/docs`
- `/redoc`

## Запуск через Docker
```bash
cp .env.example .env
docker compose up --build
```

## Auth режимы
### 1. `AUTH_MODE=firebase`
Backend ожидает Firebase ID token в заголовке:
```http
Authorization: Bearer <firebase_id_token>
```

### 2. `AUTH_MODE=mock`
Для локальной разработки можно использовать:
```http
X-Mock-User-Id: dev-user-1
X-Mock-User-Email: dev@example.com
X-Mock-User-Name: Dev User
```

## Следующий логичный этап
- добавить `gamification`
- ввести event bus / domain events
- вынести AI в отдельный provider / сервис
- добавить Redis и фоновые задачи
- подключить тесты и CI
