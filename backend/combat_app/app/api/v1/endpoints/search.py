from typing import Optional

from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_optional_user
from app.models.user import User
from app.repositories.moderation_repository import ModerationRepository
from app.repositories.search_repository import SearchRepository
from app.schemas.search import SearchResults

router = APIRouter(prefix="/search", tags=["Search"])


@router.get("/", response_model=SearchResults)
async def unified_search(
    q: str = Query(..., min_length=2),
    limit: int = Query(5, ge=1, le=20, description="Max results per category"),
    db: AsyncSession = Depends(get_db),
    current_user: Optional[User] = Depends(get_optional_user),
):
    """Public. Searches athletes, gyms, open mats, posts, reels, and
    active public text-stories (well — sequentially, but each is a single
    cheap ILIKE query; see app/repositories/search_repository.py for why
    there's no join)."""
    repo = SearchRepository(db)
    hidden = (
        await ModerationRepository(db).hidden_user_ids(current_user.id) if current_user else set()
    )
    users = [u for u in await repo.search_users(q, limit=limit) if u.id not in hidden]
    posts = [p for p in await repo.search_posts(q, limit=limit) if p.author_id not in hidden]
    reels = [r for r in await repo.search_reels(q, limit=limit) if r.author_id not in hidden]
    return SearchResults(
        users=users,
        gyms=await repo.search_gyms(q, limit=limit),
        open_mats=await repo.search_open_mats(q, limit=limit),
        posts=posts,
        reels=reels,
        stories=await repo.search_stories(q, limit=limit),
    )
