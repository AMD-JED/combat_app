"""v12: add group_sessions and group_session_enrollments

Adds:
  - group_sessions: scheduled, capacity-limited classes run by a gym
    (title, category, sport slug, starts_at, duration, intensity, capacity,
    optional price, coach).
  - group_session_enrollments: one row per (session, user), unique so
    joining is idempotent-safe.

No existing table is altered, so this runs identically on SQLite and
PostgreSQL (plain create_table / create_index, no batch mode needed).
`intensity` is an indexed VARCHAR, not a native ENUM.

Revision ID: d7a2f4b8c1e6
Revises: a3d1c5e7f9b2
Create Date: 2026-10-19 00:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'd7a2f4b8c1e6'
down_revision: Union[str, None] = 'a3d1c5e7f9b2'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        'group_sessions',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('gym_id', sa.Integer(), nullable=False),
        sa.Column('created_by', sa.Integer(), nullable=True),
        sa.Column('coach_id', sa.Integer(), nullable=True),
        sa.Column('title', sa.String(length=150), nullable=False),
        sa.Column('category', sa.String(length=60), nullable=True),
        sa.Column('description', sa.Text(), nullable=True),
        sa.Column('sport', sa.String(length=50), nullable=True),
        sa.Column('starts_at', sa.DateTime(timezone=True), nullable=False),
        sa.Column('duration_minutes', sa.Integer(), nullable=False, server_default='60'),
        sa.Column('intensity', sa.String(length=20), nullable=False, server_default='moderate'),
        sa.Column('capacity', sa.Integer(), nullable=False),
        sa.Column('price_cents', sa.Integer(), nullable=True),
        sa.Column('currency', sa.String(length=3), nullable=False, server_default='EUR'),
        sa.Column('location_override', sa.String(length=200), nullable=True),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.func.now()),
        sa.ForeignKeyConstraint(['gym_id'], ['gyms.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['created_by'], ['users.id'], ondelete='SET NULL'),
        sa.ForeignKeyConstraint(['coach_id'], ['users.id'], ondelete='SET NULL'),
    )
    op.create_index('ix_group_sessions_id', 'group_sessions', ['id'])
    op.create_index('ix_group_sessions_gym_id', 'group_sessions', ['gym_id'])
    op.create_index('ix_group_sessions_sport', 'group_sessions', ['sport'])
    op.create_index('ix_group_sessions_starts_at', 'group_sessions', ['starts_at'])
    op.create_index('ix_group_sessions_intensity', 'group_sessions', ['intensity'])

    op.create_table(
        'group_session_enrollments',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('session_id', sa.Integer(), nullable=False),
        sa.Column('user_id', sa.Integer(), nullable=False),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.func.now()),
        sa.ForeignKeyConstraint(['session_id'], ['group_sessions.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], ondelete='CASCADE'),
        sa.UniqueConstraint('session_id', 'user_id', name='uq_group_session_user'),
    )
    op.create_index('ix_group_session_enrollments_id', 'group_session_enrollments', ['id'])
    op.create_index('ix_group_session_enrollments_session_id', 'group_session_enrollments', ['session_id'])
    op.create_index('ix_group_session_enrollments_user_id', 'group_session_enrollments', ['user_id'])


def downgrade() -> None:
    op.drop_index('ix_group_session_enrollments_user_id', table_name='group_session_enrollments')
    op.drop_index('ix_group_session_enrollments_session_id', table_name='group_session_enrollments')
    op.drop_index('ix_group_session_enrollments_id', table_name='group_session_enrollments')
    op.drop_table('group_session_enrollments')
    op.drop_index('ix_group_sessions_intensity', table_name='group_sessions')
    op.drop_index('ix_group_sessions_starts_at', table_name='group_sessions')
    op.drop_index('ix_group_sessions_sport', table_name='group_sessions')
    op.drop_index('ix_group_sessions_gym_id', table_name='group_sessions')
    op.drop_index('ix_group_sessions_id', table_name='group_sessions')
    op.drop_table('group_sessions')
