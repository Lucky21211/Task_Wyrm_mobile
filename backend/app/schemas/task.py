from datetime import datetime

from pydantic import BaseModel, ConfigDict, field_validator

from app.models.task import TaskPriority, TaskStatus


class TaskCreate(BaseModel):
    title: str
    description: str | None = None
    status: TaskStatus = TaskStatus.todo
    priority: TaskPriority = TaskPriority.medium
    due_date: datetime | None = None

    @field_validator('title')
    @classmethod
    def validate_title(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError('Title must not be empty')
        return value
    
    @field_validator('description')
    @classmethod
    def normalize_description(cls, value: str | None) -> str | None:
        if value is None:
            return value
        value = value.strip()
        return value or None


class TaskUpdate(BaseModel):
    title: str | None = None
    description: str | None = None
    status: TaskStatus | None = None
    priority: TaskPriority | None = None
    due_date: datetime | None = None

    @field_validator('title')
    @classmethod
    def validate_title(cls, value: str | None) -> str | None:
        if value is None:
            return value
        value = value.strip()
        if not value:
            raise ValueError('Title must not be empty')
        return value
    
    @field_validator('description')
    @classmethod
    def normalize_description(cls, value: str | None) -> str | None:
        if value is None:
            return value
        value = value.strip()
        return value or None


class TaskRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    title: str
    description: str | None = None
    status: TaskStatus
    priority: TaskPriority
    created_at: datetime
    updated_at: datetime
    due_date: datetime | None = None
    completed_at: datetime | None = None


class TaskListMeta(BaseModel):
    total: int
    limit: int
    offset: int


class TaskListResponse(BaseModel):
    items: list[TaskRead]
    meta: TaskListMeta

import enum

class TaskSortBy(str, enum.Enum):
    created_at = 'created_at'
    title = 'title'
    priority = 'priority'
    status = 'status'


class SortOrder(str, enum.Enum):
    asc = 'asc'
    desc = 'desc'


class TaskSummaryRead(BaseModel):
    todo: int
    in_progress: int
    done: int
    total: int