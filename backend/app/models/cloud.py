from datetime import date, datetime

from sqlalchemy import BigInteger, Date, DateTime, ForeignKey, Integer, JSON, String, Text, func
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base, TimestampMixin, UUIDPrimaryKeyMixin


class CompanionProfile(Base):
    __tablename__ = 'companion_profiles'

    user_id: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    settings: Mapped[dict] = mapped_column(JSON, default=dict)


class Quest(UUIDPrimaryKeyMixin, TimestampMixin, Base):
    __tablename__ = 'quests'

    user_id: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), index=True)
    title: Mapped[str] = mapped_column(String(180))


class TaskPlan(Base):
    __tablename__ = 'task_plans'

    task_id: Mapped[str] = mapped_column(ForeignKey('tasks.id', ondelete='CASCADE'), primary_key=True)
    quest_id: Mapped[str | None] = mapped_column(ForeignKey('quests.id', ondelete='SET NULL'), index=True)
    plan_on: Mapped[date | None] = mapped_column(Date)
    minutes: Mapped[int] = mapped_column(Integer, default=15)
    position: Mapped[int] = mapped_column(Integer, default=0)
    focus_note: Mapped[str] = mapped_column(Text, default='')


class AppliedChange(Base):
    __tablename__ = 'workspace_changes'

    user_id: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    change_id: Mapped[str] = mapped_column(String(36), primary_key=True)
    applied_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class DailyChatUsage(Base):
    __tablename__ = 'daily_chat_usage'

    user_id: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    day: Mapped[date] = mapped_column(Date, primary_key=True)
    calls: Mapped[int] = mapped_column(Integer, default=0)


class QuestMember(Base):
    __tablename__ = 'quest_members'

    quest_id: Mapped[str] = mapped_column(ForeignKey('quests.id', ondelete='CASCADE'), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    status: Mapped[str] = mapped_column(String(12), default='invited')


class RecoveryKey(Base):
    __tablename__ = 'recovery_keys'

    user_id: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    digest: Mapped[str | None] = mapped_column(String(64))
    revoked_before: Mapped[int] = mapped_column(BigInteger, default=0)


class TaskRoutine(Base):
    __tablename__ = 'task_routines'

    task_id: Mapped[str] = mapped_column(ForeignKey('tasks.id', ondelete='CASCADE'), primary_key=True)
    weekdays: Mapped[list] = mapped_column(JSON, default=list)
    reminder: Mapped[str | None] = mapped_column(String(5))
    original_day: Mapped[date | None] = mapped_column(Date)



class TaskAssessment(Base):
    __tablename__ = 'task_assessments'

    task_id: Mapped[str] = mapped_column(ForeignKey('tasks.id', ondelete='CASCADE'), primary_key=True)
    revision: Mapped[str] = mapped_column(String(36))
    prompt: Mapped[str] = mapped_column(Text)
    difficulty: Mapped[int | None] = mapped_column(Integer)
    reason: Mapped[str] = mapped_column(Text, default='')
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    next_attempt: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), index=True)


class ChecklistItem(Base):
    __tablename__ = 'task_checklist_items'

    task_id: Mapped[str] = mapped_column(ForeignKey('tasks.id', ondelete='CASCADE'), primary_key=True)
    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    title: Mapped[str] = mapped_column(String(255))
    position: Mapped[int] = mapped_column(Integer)
    done: Mapped[bool] = mapped_column(default=False)
