"""Quest invitations and one-time recovery keys."""
import sqlalchemy as sa
from alembic import op

revision = '20261124_team'
down_revision = '20261124_cloud'
branch_labels = None
depends_on = None


def upgrade():
    op.create_table('quest_members', sa.Column('quest_id', sa.String(), sa.ForeignKey('quests.id', ondelete='CASCADE'), primary_key=True),
                    sa.Column('user_id', sa.String(), sa.ForeignKey('users.id', ondelete='CASCADE'), primary_key=True),
                    sa.Column('status', sa.String(12), nullable=False))
    op.create_table('recovery_keys', sa.Column('user_id', sa.String(), sa.ForeignKey('users.id', ondelete='CASCADE'), primary_key=True),
                    sa.Column('digest', sa.String(64)), sa.Column('revoked_before', sa.BigInteger(), nullable=False))


def downgrade():
    op.drop_table('recovery_keys')
    op.drop_table('quest_members')

