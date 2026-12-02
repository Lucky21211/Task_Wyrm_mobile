"""init

Revision ID: 20260328_0001
Revises: 
Create Date: 2026-03-28 00:00:00.000000
"""
from __future__ import annotations

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


revision = '20260328_0001'
down_revision = None
branch_labels = None
depends_on = None


taskstatus = postgresql.ENUM('todo', 'in_progress', 'done', name='taskstatus')
taskpriority = postgresql.ENUM('low', 'medium', 'high', name='taskpriority')


def upgrade() -> None:
    taskstatus.create(op.get_bind(), checkfirst=True)
    taskpriority.create(op.get_bind(), checkfirst=True)

    op.create_table(
        'users',
        sa.Column('external_id', sa.String(length=255), nullable=False),
        sa.Column('email', sa.String(length=255), nullable=True),
        sa.Column('display_name', sa.String(length=255), nullable=True),
        sa.Column('timezone', sa.String(length=64), nullable=True),
        sa.Column('auth_provider', sa.String(length=50), nullable=False),
        sa.Column('id', sa.String(), nullable=False),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
        sa.Column('updated_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
        sa.PrimaryKeyConstraint('id', name=op.f('pk_users')),
        sa.UniqueConstraint('email', name=op.f('uq_users_email')),
        sa.UniqueConstraint('external_id', name=op.f('uq_users_external_id')),
    )
    op.create_index(op.f('ix_users_external_id'), 'users', ['external_id'], unique=False)

    op.create_table(
        'tasks',
        sa.Column('user_id', sa.String(), nullable=False),
        sa.Column('title', sa.String(length=255), nullable=False),
        sa.Column('description', sa.Text(), nullable=True),
        sa.Column(
            'status',
            postgresql.ENUM('todo', 'in_progress', 'done', name='taskstatus', create_type=False),
            nullable=False,
        ),
        sa.Column(
            'priority',
            postgresql.ENUM('low', 'medium', 'high', name='taskpriority', create_type=False),
            nullable=False,
        ),
        sa.Column('id', sa.String(), nullable=False),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
        sa.Column('updated_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], name=op.f('fk_tasks_user_id_users'), ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('id', name=op.f('pk_tasks')),
    )
    op.create_index(op.f('ix_tasks_user_id'), 'tasks', ['user_id'], unique=False)


def downgrade() -> None:
    op.drop_index(op.f('ix_tasks_user_id'), table_name='tasks')
    op.drop_table('tasks')
    op.drop_index(op.f('ix_users_external_id'), table_name='users')
    op.drop_table('users')
    taskpriority.drop(op.get_bind(), checkfirst=True)
    taskstatus.drop(op.get_bind(), checkfirst=True)