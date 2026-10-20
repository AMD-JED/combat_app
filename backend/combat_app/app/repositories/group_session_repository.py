from datetime import datetime
from typing import List, Optional

from sqlalchemy import and_, func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.gym import Gym
from app.models.group_session import GroupSession, GroupSessionEnrollment
from app.repositories.base_repository import BaseRepository

# Upper bound on rows pulled before Python-side filtering (sport lives in a
# JSON column, which is filtered in Python for cross-dialect safety).
CANDIDATE_CAP = 500


class GroupSessionRepository(BaseRepository[GroupSession]):
    def __init__(self, db: AsyncSession):
        super().__init__(GroupSession, db)

    def _loaded(self):
        return (selectinload(GroupSession.gym), selectinload(GroupSession.coach))

    async def get_full(self, session_id: int) -> Optional[GroupSession]:
        result = await self.db.execute(
            select(GroupSession).options(*self._loaded()).where(GroupSession.id == session_id)
        )
        return result.scalar_one_or_none()

    async def list_upcoming(
        self, now: datetime, gym_id: Optional[int] = None
    ) -> List[GroupSession]:
        """Sessions of active gyms starting at or after `now`, soonest first.
        `now` is compared in SQL, so callers pass the same tz convention the
        column uses (aware-UTC works on both SQLite and PostgreSQL)."""
        conditions = [GroupSession.starts_at >= now, Gym.is_active.is_(True)]
        if gym_id is not None:
            conditions.append(GroupSession.gym_id == gym_id)
        result = await self.db.execute(
            select(GroupSession)
            .join(Gym, Gym.id == GroupSession.gym_id)
            .options(*self._loaded())
            .where(and_(*conditions))
            .order_by(GroupSession.starts_at.asc())
            .limit(CANDIDATE_CAP)
        )
        return list(result.scalars().all())

    async def count_enrolled(self, session_id: int) -> int:
        result = await self.db.execute(
            select(func.count())
            .select_from(GroupSessionEnrollment)
            .where(GroupSessionEnrollment.session_id == session_id)
        )
        return result.scalar_one()

    async def get_enrollment(self, session_id: int, user_id: int) -> Optional[GroupSessionEnrollment]:
        result = await self.db.execute(
            select(GroupSessionEnrollment).where(
                and_(
                    GroupSessionEnrollment.session_id == session_id,
                    GroupSessionEnrollment.user_id == user_id,
                )
            )
        )
        return result.scalar_one_or_none()

    async def enroll(self, session_id: int, user_id: int) -> GroupSessionEnrollment:
        entry = GroupSessionEnrollment(session_id=session_id, user_id=user_id)
        self.db.add(entry)
        await self.db.flush()
        await self.db.refresh(entry)
        return entry

    async def cancel_enrollment(self, session_id: int, user_id: int) -> bool:
        existing = await self.get_enrollment(session_id, user_id)
        if not existing:
            return False
        await self.db.delete(existing)
        await self.db.flush()
        return True
