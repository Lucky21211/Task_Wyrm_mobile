"""Checklist steps within a task."""
import sqlalchemy as sa
from alembic import op

revision = '20261125_checklist'
down_revision = '20261125_assessments'
branch_labels = None
depends_on = None


def upgrade():
    op.create_table('task_checklist_items',
        sa.Column('task_id', sa.String(), sa.ForeignKey('tasks.id', ondelete='CASCADE'), primary_key=True),
        sa.Column('id', sa.String(36), primary_key=True), sa.Column('title', sa.String(255), nullable=False),
        sa.Column('position', sa.Integer(), nullable=False), sa.Column('done', sa.Boolean(), nullable=False))


def downgrade():
    op.drop_table('task_checklist_items')
