from __future__ import annotations

from sqlalchemy import ForeignKey, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin, UUIDPrimaryKeyMixin


class Friendship(UUIDPrimaryKeyMixin, TimestampMixin, Base):
    __tablename__ = 'friendships'
    __table_args__ = (
        UniqueConstraint('user_id', 'friend_id', name='uq_friendship_user_friend'),
    )

    user_id: Mapped[str] = mapped_column(
        ForeignKey('users.id', ondelete='CASCADE'),
        index=True,
        nullable=False,
    )
    friend_id: Mapped[str] = mapped_column(
        ForeignKey('users.id', ondelete='CASCADE'),
        index=True,
        nullable=False,
    )

    user = relationship(
        'User',
        foreign_keys=[user_id],
        back_populates='sent_friendships',
    )
    friend = relationship(
        'User',
        foreign_keys=[friend_id],
        back_populates='received_friendships',
    )