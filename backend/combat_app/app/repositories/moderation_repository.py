from typing import List, Set

from sqlalchemy import and_, delete, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.moderation import Feedback, Report, UserBlock
from app.models.user import User, follows


class ModerationRepository:
    def __init__(self, db: AsyncSession):
        self.db = db

    # ── blocks ──────────────────────────────────────────────
    async def is_blocked_either_way(self, a: int, b: int) -> bool:
        result = await self.db.execute(
            select(UserBlock.id).where(
                or_(
                    and_(UserBlock.blocker_id == a, UserBlock.blocked_id == b),
                    and_(UserBlock.blocker_id == b, UserBlock.blocked_id == a),
                )
            ).limit(1)
        )
        return result.first() is not None

    async def hidden_user_ids(self, user_id: int) -> Set[int]:
        """Ids the user must not see (blocked by them) nor be seen by
        (users who blocked them): the relationship is symmetric in effect."""
        result = await self.db.execute(
            select(UserBlock.blocker_id, UserBlock.blocked_id).where(
                or_(UserBlock.blocker_id == user_id, UserBlock.blocked_id == user_id)
            )
        )
        ids: Set[int] = set()
        for blocker, blocked in result.all():
            ids.add(blocked if blocker == user_id else blocker)
        return ids

    async def block(self, blocker_id: int, blocked_id: int) -> bool:
        """Returns False when the block already existed. Also drops the
        follow relationship in both directions."""
        existing = await self.db.execute(
            select(UserBlock).where(
                UserBlock.blocker_id == blocker_id, UserBlock.blocked_id == blocked_id
            )
        )
        created = existing.scalar_one_or_none() is None
        if created:
            self.db.add(UserBlock(blocker_id=blocker_id, blocked_id=blocked_id))
        await self.db.execute(
            delete(follows).where(
                or_(
                    and_(follows.c.follower_id == blocker_id, follows.c.followed_id == blocked_id),
                    and_(follows.c.follower_id == blocked_id, follows.c.followed_id == blocker_id),
                )
            )
        )
        return created

    async def unblock(self, blocker_id: int, blocked_id: int) -> None:
        await self.db.execute(
            delete(UserBlock).where(
                UserBlock.blocker_id == blocker_id, UserBlock.blocked_id == blocked_id
            )
        )

    async def list_blocked_users(self, blocker_id: int) -> List[User]:
        result = await self.db.execute(
            select(User)
            .join(UserBlock, UserBlock.blocked_id == User.id)
            .where(UserBlock.blocker_id == blocker_id)
            .order_by(UserBlock.id.desc())
        )
        return list(result.scalars().all())

    # ── reports / feedback ─────────────────────────────────
    async def create_report(self, reporter_id: int, **fields) -> Report:
        report = Report(reporter_id=reporter_id, **fields)
        self.db.add(report)
        await self.db.flush()
        return report

    async def create_feedback(self, user_id: int, **fields) -> Feedback:
        fb = Feedback(user_id=user_id, **fields)
        self.db.add(fb)
        await self.db.flush()
        return fb
