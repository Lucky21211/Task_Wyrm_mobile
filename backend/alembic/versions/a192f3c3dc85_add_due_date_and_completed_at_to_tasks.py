"""add due_date and completed_at to tasks

Revision ID: a192f3c3dc85
Revises: 20260328_0001
Create Date: 2026-03-31 12:23:46.181785
"""
from __future__ import annotations

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision = 'a192f3c3dc85'
down_revision = '20260328_0001'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column('tasks', sa.Column('due_date', sa.DateTime(timezone=True), nullable=True))
    op.add_column('tasks', sa.Column('completed_at', sa.DateTime(timezone=True), nullable=True))


def downgrade() -> None:
    op.drop_column('tasks', 'completed_at')
    op.drop_column('tasks', 'due_date')