"""Durable task assessments and retry queue."""
import sqlalchemy as sa
from alembic import op

revision = '20261125_assessments'
down_revision = '20261124_routines'
branch_labels = None
depends_on = None


def upgrade():
    op.create_table('task_assessments',
        sa.Column('task_id', sa.String(), sa.ForeignKey('tasks.id', ondelete='CASCADE'), primary_key=True),
        sa.Column('revision', sa.String(36), nullable=False),
        sa.Column('prompt', sa.Text(), nullable=False),
        sa.Column('difficulty', sa.Integer()), sa.Column('reason', sa.Text(), nullable=False),
        sa.Column('attempts', sa.Integer(), nullable=False),
        sa.Column('next_attempt', sa.DateTime(timezone=True), index=True))


def downgrade():
    op.drop_table('task_assessments')
