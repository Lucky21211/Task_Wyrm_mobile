"""Persist recurring task rules separately from individual occurrences."""
import sqlalchemy as sa
from alembic import op

revision = '20261124_routines'
down_revision = '20261124_team'
branch_labels = None
depends_on = None


def upgrade():
    op.create_table('task_routines', sa.Column('task_id', sa.String(), sa.ForeignKey('tasks.id', ondelete='CASCADE'), primary_key=True),
                    sa.Column('weekdays', sa.JSON(), nullable=False), sa.Column('reminder', sa.String(5)), sa.Column('original_day', sa.Date()))


def downgrade():
    op.drop_table('task_routines')

