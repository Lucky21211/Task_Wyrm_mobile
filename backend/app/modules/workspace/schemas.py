import base64
import binascii
from datetime import date, datetime
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, field_validator, model_validator

from app.models.task import TaskPriority, TaskStatus

Title = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=180)]
StepTitle = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=255)]
ShortText = Annotated[str, StringConstraints(strip_whitespace=True, max_length=150)]
DateKey = Annotated[str, StringConstraints(pattern=r'^\d{4}-\d{2}-\d{2}$')]


class StrictModel(BaseModel):
    model_config = ConfigDict(extra='forbid')


class ProfileFields(StrictModel):
    name: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=80)] = 'Путешественник'
    bio: ShortText = ''
    dragon_name: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=35)] = 'Люми'
    cover: Literal['sky', 'dawn', 'aurora'] = 'sky'
    cave_light: Literal['dawn', 'crystal', 'ember'] = 'dawn'
    avatar: str = 'cloud'
    pinned_quest: UUID | None = None
    badges: list[Literal['first', 'five', 'quest', 'wings']] = Field(default_factory=list, max_length=3)
    focus_minutes: int = Field(25, ge=1, le=180)
    timezone: str = Field('Europe/Moscow', max_length=64)
    planning_time: Literal['Любое время', 'Утро', 'День', 'Вечер'] = 'Любое время'
    tone: Literal['Спокойный', 'Краткий', 'Подбадривающий'] = 'Спокойный'
    memories: list[ShortText] = Field(default_factory=list, max_length=20)
    share_goal: bool = False
    share_stats: bool = False
    share_badges: bool = False
    main_task: UUID | None = None
    main_day: date | None = None
    quiet_from: int = Field(22, ge=0, le=23)
    quiet_until: int = Field(8, ge=0, le=23)

    @field_validator('avatar')
    @classmethod
    def valid_avatar(cls, value: str) -> str:
        if value in ('cloud', 'moon', 'star', 'dragon'):
            return value
        prefix, sep, data = value.partition(',')
        if not sep or prefix not in ('data:image/png;base64', 'data:image/jpeg;base64') or len(data) > 360000:
            raise ValueError('Выберите PNG или JPEG до 256 КБ')
        try:
            image = base64.b64decode(data, validate=True)
        except binascii.Error as error:
            raise ValueError('Некорректное изображение') from error
        if not (image.startswith(b'\x89PNG\r\n\x1a\n') or image.startswith(b'\xff\xd8\xff')):
            raise ValueError('Требуется PNG или JPEG')
        return value

    @field_validator('timezone')
    @classmethod
    def valid_zone(cls, value: str) -> str:
        from zoneinfo import ZoneInfo, ZoneInfoNotFoundError
        try:
            ZoneInfo(value)
        except (ZoneInfoNotFoundError, ValueError):
            raise ValueError('Неизвестный часовой пояс')
        return value


class QuestEdit(StrictModel):
    id: UUID
    title: Title


class ChecklistEdit(StrictModel):
    id: UUID
    title: StepTitle
    position: int = Field(ge=0, le=10000)
    done: bool = False


class TaskEdit(StrictModel):
    checklist: list[ChecklistEdit] = Field(default_factory=list, max_length=30)
    id: UUID
    create: bool = False
    title: StepTitle | None = None
    description: str | None = Field(None, max_length=10000)
    status: TaskStatus | None = None
    priority: TaskPriority | None = None
    due_date: datetime | None = None
    plan_on: date | None = None
    quest_id: UUID | None = None
    minutes: int | None = Field(None, ge=1, le=1440)
    position: int | None = Field(None, ge=0, le=1000000)
    focus_note: str | None = Field(None, max_length=4000)
    weekdays: list[Annotated[int, Field(ge=1, le=7)]] = Field(default_factory=list, max_length=7)
    reminder: str | None = Field(None, pattern=r'^([01][0-9]|2[0-3]):[0-5][0-9]$')

    @model_validator(mode='after')
    def validate_fields(self):
        required = {'title', 'status', 'priority', 'minutes', 'position', 'focus_note'}
        if any(getattr(self, field) is None for field in self.model_fields_set & required):
            raise ValueError('Пустое значение недопустимо')
        if self.create and not self.title:
            raise ValueError('Укажите название задачи')
        return self


class Change(StrictModel):
    id: UUID
    quests: list[QuestEdit] = Field(default_factory=list, max_length=30)
    tasks: list[TaskEdit] = Field(default_factory=list, max_length=150)
    remove_tasks: list[UUID] = Field(default_factory=list, max_length=150)
    profile: ProfileFields | None = None

