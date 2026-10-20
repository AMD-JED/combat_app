from datetime import datetime, timezone
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_active_user, get_optional_user
from app.models.group_session import GroupSession
from app.models.user import User
from app.repositories.group_session_repository import GroupSessionRepository
from app.schemas.group_session import GroupSessionResponse
from app.utils.datetime_utils import as_utc

router = APIRouter(prefix="/group-sessions", tags=["Group Sessions"])


async def build_group_session_response(
    gs: GroupSession, repo: GroupSessionRepository, current_user_id: Optional[int]
) -> GroupSessionResponse:
    """Shared with app/api/v1/endpoints/gyms.py (nested create/list)."""
    enrolled = await repo.count_enrolled(gs.id)
    is_enrolled = False
    if current_user_id is not None:
        is_enrolled = (await repo.get_enrollment(gs.id, current_user_id)) is not None
    coach = gs.coach
    return GroupSessionResponse(
        id=gs.id,
        gym_id=gs.gym_id,
        gym_name=gs.gym.name if gs.gym else "",
        title=gs.title,
        category=gs.category,
        description=gs.description,
        sport=gs.sport,
        starts_at=gs.starts_at,
        duration_minutes=gs.duration_minutes,
        intensity=gs.intensity,
        capacity=gs.capacity,
        enrolled_count=enrolled,
        slots_left=max(gs.capacity - enrolled, 0),
        price_cents=gs.price_cents,
        currency=gs.currency,
        coach_id=gs.coach_id,
        coach_name=coach.full_name if coach else None,
        coach_username=coach.username if coach else None,
        coach_avatar_url=coach.avatar_url if coach else None,
        location=gs.location_override or (gs.gym.location if gs.gym else None),
        is_enrolled_by_me=is_enrolled,
        created_at=gs.created_at,
    )


def session_matches(gs: GroupSession, q: Optional[str], sport: Optional[str]) -> bool:
    if sport:
        # A session without its own sport inherits the gym's offered sports.
        if gs.sport:
            if gs.sport != sport:
                return False
        elif sport not in ((gs.gym.sports if gs.gym else None) or []):
            return False
    if q:
        needle = q.lower()
        haystack = " ".join(
            filter(None, [gs.title, gs.category, gs.description, gs.gym.name if gs.gym else None,
                          gs.coach.full_name if gs.coach else None])
        ).lower()
        if needle not in haystack:
            return False
    return True


@router.get("/", response_model=List[GroupSessionResponse])
async def list_group_sessions(
    q: Optional[str] = Query(None, min_length=1),
    sport: Optional[str] = Query(None, description="Sport.slug, e.g. 'combat'"),
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=50),
    current_user: Optional[User] = Depends(get_optional_user),
    db: AsyncSession = Depends(get_db),
):
    """Upcoming group sessions of active gyms, soonest first."""
    repo = GroupSessionRepository(db)
    now = datetime.now(timezone.utc)
    candidates = await repo.list_upcoming(now)
    matched = [gs for gs in candidates if session_matches(gs, q, sport)]
    page = matched[skip: skip + limit]
    uid = current_user.id if current_user else None
    return [await build_group_session_response(gs, repo, uid) for gs in page]


@router.get("/{session_id}", response_model=GroupSessionResponse)
async def get_group_session(
    session_id: int,
    current_user: Optional[User] = Depends(get_optional_user),
    db: AsyncSession = Depends(get_db),
):
    repo = GroupSessionRepository(db)
    gs = await repo.get_full(session_id)
    if not gs:
        raise HTTPException(status_code=404, detail="Session not found")
    return await build_group_session_response(gs, repo, current_user.id if current_user else None)


@router.post("/{session_id}/join", response_model=GroupSessionResponse, status_code=status.HTTP_201_CREATED)
async def join_group_session(
    session_id: int,
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    repo = GroupSessionRepository(db)
    gs = await repo.get_full(session_id)
    if not gs or (gs.gym and not gs.gym.is_active):
        raise HTTPException(status_code=404, detail="Session not found")

    if as_utc(gs.starts_at) < datetime.now(timezone.utc):
        raise HTTPException(status_code=400, detail="This session has already started")
    if await repo.get_enrollment(session_id, current_user.id):
        raise HTTPException(status_code=400, detail="Already enrolled in this session")
    # Check-then-insert is not atomic; the unique constraint still stops a
    # double enrolment, and a rare one-seat overshoot under a race is an
    # accepted MVP trade-off (documented in PROJECT_STATUS).
    if await repo.count_enrolled(session_id) >= gs.capacity:
        raise HTTPException(status_code=409, detail="This session is full")

    await repo.enroll(session_id, current_user.id)
    await db.commit()
    return await build_group_session_response(gs, repo, current_user.id)


@router.delete("/{session_id}/join", status_code=status.HTTP_204_NO_CONTENT)
async def leave_group_session(
    session_id: int,
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    repo = GroupSessionRepository(db)
    if not await repo.cancel_enrollment(session_id, current_user.id):
        raise HTTPException(status_code=400, detail="You are not enrolled in this session")
    await db.commit()


@router.delete("/{session_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_group_session(
    session_id: int,
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    repo = GroupSessionRepository(db)
    gs = await repo.get_full(session_id)
    if not gs:
        raise HTTPException(status_code=404, detail="Session not found")
    if not gs.gym or gs.gym.owner_id != current_user.id:
        raise HTTPException(status_code=403, detail="Only the gym owner can delete its sessions")
    # ORM delete (not the bulk repo.delete) so enrollments cascade on SQLite too.
    await db.delete(gs)
    await db.commit()
