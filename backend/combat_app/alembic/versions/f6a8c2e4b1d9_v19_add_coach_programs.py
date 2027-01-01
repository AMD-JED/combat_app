"""v19: coach training programs

Revision ID: f6a8c2e4b1d9
Revises: e5b9c1d3a7f2
Create Date: 2026-12-26 00:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = 'f6a8c2e4b1d9'
down_revision: Union[str, None] = 'e5b9c1d3a7f2'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _id():
    return sa.Column('id', sa.Integer(), primary_key=True)


def _fk(name: str, target: str):
    return sa.Column(name, sa.Integer(), sa.ForeignKey(target, ondelete='CASCADE'), nullable=False)


def _now(name: str):
    return sa.Column(name, sa.DateTime(timezone=True), server_default=sa.func.now())


TABLES = ('programs', 'program_days', 'program_exercises',
          'program_enrollments', 'program_day_completions')


def upgrade() -> None:
    # main.py may already have created them (create_all when DEBUG=true).
    existing = set(sa.inspect(op.get_bind()).get_table_names())

    def create(name, indexed, *items):
        if name in existing:
            return
        op.create_table(name, *items)
        for column in ('id', *indexed):
            op.create_index(f'ix_{name}_{column}', name, [column])

    create('programs', ['coach_id'],
           _id(), _fk('coach_id', 'users.id'),
           sa.Column('title', sa.String(150), nullable=False),
           sa.Column('description', sa.Text()),
           sa.Column('is_published', sa.Boolean(), nullable=False),
           _now('created_at'))
    create('program_days', ['program_id'],
           _id(), _fk('program_id', 'programs.id'),
           sa.Column('week_number', sa.Integer(), nullable=False),
           sa.Column('day_number', sa.Integer(), nullable=False),
           sa.Column('title', sa.String(150)),
           sa.UniqueConstraint('program_id', 'week_number', 'day_number', name='uq_program_day'))
    create('program_exercises', ['day_id'],
           _id(), _fk('day_id', 'program_days.id'),
           sa.Column('position', sa.Integer(), nullable=False),
           sa.Column('name', sa.String(120), nullable=False),
           sa.Column('sets', sa.Integer()),
           sa.Column('reps', sa.String(40)),
           sa.Column('rest_seconds', sa.Integer()),
           sa.Column('notes', sa.String(500)),
           sa.Column('video_url', sa.String(500)))
    create('program_enrollments', ['program_id', 'user_id'],
           _id(), _fk('program_id', 'programs.id'), _fk('user_id', 'users.id'),
           _now('created_at'),
           sa.UniqueConstraint('program_id', 'user_id', name='uq_program_user'))
    create('program_day_completions', ['day_id', 'user_id'],
           _id(), _fk('day_id', 'program_days.id'), _fk('user_id', 'users.id'),
           _now('completed_at'),
           sa.UniqueConstraint('day_id', 'user_id', name='uq_program_day_user'))


def downgrade() -> None:
    for name in reversed(TABLES):
        op.drop_table(name)
