"""
Prepare an EMPTY production database.

The Alembic history starts from an empty "baseline" revision (the first
tables were created by SQLAlchemy create_all during early development), so
`alembic upgrade head` cannot build a database from nothing. This script:

  - empty database  -> create every table from the current models, then
                       `alembic stamp head` (the schema is already current)
  - existing tables -> does nothing; the normal `alembic upgrade head` that
                       follows applies any new migration

Run by start.sh before `alembic upgrade head`; safe to run on every boot.
"""
import asyncio

from alembic import command
from alembic.config import Config
from sqlalchemy import inspect

from app.core.database import Base, engine
from app.models import *  # noqa: F401,F403  (register every table)


async def _prepare() -> bool:
    """Everything async happens inside ONE event loop: asyncpg connections
    are bound to the loop that opened them, so several asyncio.run() calls
    on the same pooled engine fail with "attached to a different loop"."""
    async with engine.connect() as conn:
        tables = await conn.run_sync(lambda c: inspect(c).get_table_names())
    empty = "users" not in tables
    if empty:
        print("[init_db] empty database: creating tables from the models")
        async with engine.begin() as conn:
            await conn.run_sync(Base.metadata.create_all)
    await engine.dispose()
    return empty


def main() -> None:
    if asyncio.run(_prepare()):
        # Alembic runs its own loop/engine, after ours is closed.
        command.stamp(Config("alembic.ini"), "head")
        print("[init_db] stamped at alembic head")
    else:
        print("[init_db] tables already exist: leaving them to alembic upgrade")


if __name__ == "__main__":
    main()
