from typing import List, Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.program import Program, ProgramEnrollment
from app.models.user import follows
from app.repositories.base_repository import BaseRepository


class ProgramRepository(BaseRepository[Program]):
    def __init__(self, db: AsyncSession):
        super().__init__(Program, db)

    async def get_full(self, program_id: int) -> Optional[Program]:
        result = await self.db.execute(
            select(Program).where(Program.id == program_id)
            .execution_options(populate_existing=True)
        )
        return result.scalar_one_or_none()

    async def follows_coach(self, user_id: int, coach_id: int) -> bool:
        result = await self.db.execute(
            select(follows.c.follower_id).where(
                follows.c.follower_id == user_id, follows.c.followed_id == coach_id
            )
        )
        return result.first() is not None

    async def list_own(self, coach_id: int) -> List[Program]:
        return await self._list(Program.coach_id == coach_id)

    async def list_visible(
        self, user_id: int, coach_id: Optional[int] = None, enrolled_only: bool = False
    ) -> List[Program]:
        """Published programs of coaches that `user_id` follows."""
        followed = select(follows.c.followed_id).where(follows.c.follower_id == user_id)
        conditions = [Program.is_published.is_(True), Program.coach_id.in_(followed)]
        if coach_id is not None:
            conditions.append(Program.coach_id == coach_id)
        if enrolled_only:
            mine = select(ProgramEnrollment.program_id).where(ProgramEnrollment.user_id == user_id)
            conditions.append(Program.id.in_(mine))
        return await self._list(*conditions)

    async def _list(self, *conditions) -> List[Program]:
        result = await self.db.execute(
            select(Program).where(*conditions)
            .order_by(Program.created_at.desc(), Program.id.desc())
            .limit(100)
        )
        return list(result.scalars().all())
