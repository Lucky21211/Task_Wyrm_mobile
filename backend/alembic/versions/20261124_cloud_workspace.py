"""Add the Cloud workspace without changing existing account or task rows."""
import sqlalchemy as sa
from alembic import op

revision = '20261124_cloud'
down_revision = 'a192f3c3dc85'
branch_labels = None
depends_on = None


def upgrade():
    op.create_table('companion_profiles', sa.Column('user_id', sa.String(), sa.ForeignKey('users.id', ondelete='CASCADE'), primary_key=True),
                    sa.Column('settings', sa.JSON(), nullable=False))
    op.create_table('quests', sa.Column('id', sa.String(), primary_key=True),
                    sa.Column('user_id', sa.String(), sa.ForeignKey('users.id', ondelete='CASCADE'), nullable=False, index=True),
                    sa.Column('title', sa.String(180), nullable=False),
                    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
                    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()))
    op.create_table('task_plans', sa.Column('task_id', sa.String(), sa.ForeignKey('tasks.id', ondelete='CASCADE'), primary_key=True),
                    sa.Column('quest_id', sa.String(), sa.ForeignKey('quests.id', ondelete='SET NULL'), index=True),
                    sa.Column('plan_on', sa.Date()), sa.Column('minutes', sa.Integer(), nullable=False),
                    sa.Column('position', sa.Integer(), nullable=False), sa.Column('focus_note', sa.Text(), nullable=False))
    op.create_table('workspace_changes', sa.Column('user_id', sa.String(), sa.ForeignKey('users.id', ondelete='CASCADE'), primary_key=True),
                    sa.Column('change_id', sa.String(36), primary_key=True),
                    sa.Column('applied_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()))
    op.create_table('daily_chat_usage', sa.Column('user_id', sa.String(), sa.ForeignKey('users.id', ondelete='CASCADE'), primary_key=True),
                    sa.Column('day', sa.Date(), primary_key=True), sa.Column('calls', sa.Integer(), nullable=False))


def downgrade():
    for table in ('daily_chat_usage', 'workspace_changes', 'task_plans', 'quests', 'companion_profiles'):
        op.drop_table(table)

