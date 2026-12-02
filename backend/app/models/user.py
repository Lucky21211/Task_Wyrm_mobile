from __future__ import annotations

from sqlalchemy import String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin, UUIDPrimaryKeyMixin


class User(UUIDPrimaryKeyMixin, TimestampMixin, Base):
    __tablename__ = 'users'

    external_id: Mapped[str] = mapped_column(String(255), unique=True, index=True, nullable=False)
    email: Mapped[str | None] = mapped_column(String(255), unique=True, nullable=True)
    display_name: Mapped[str | None] = mapped_column(String(255), nullable=True)
    timezone: Mapped[str | None] = mapped_column(String(64), nullable=True)
    auth_provider: Mapped[str] = mapped_column(String(50), default='jwt', nullable=False)
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)

    tasks = relationship('Task', back_populates='user', cascade='all, delete-orphan')

    sent_friendships = relationship(
        'Friendship',
        foreign_keys='Friendship.user_id',
        back_populates='user',
        cascade='all, delete-orphan',
    )
    received_friendships = relationship(
        'Friendship',
        foreign_keys='Friendship.friend_id',
        back_populates='friend',
        cascade='all, delete-orphan',
    )