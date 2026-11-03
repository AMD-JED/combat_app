from datetime import datetime, timezone
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_active_user, get_optional_user
from app.models.user import User
from app.repositories.open_mat_repository import OpenMatRepository
from app.schemas.open_mat import OpenMatResponse, OpenMatRSVPResponse
from app.utils.datetime_utils import next_open_mat_occurrence

router = APIRouter(prefix="/open-mats", tags=["Open Mats"])


async def _to_open_mat_response(
    open_mat, repo: OpenMatRepository, current_user_id: Optional[int]
) -> OpenMatResponse:
    """Mirrors app/api/v1/endpoints/gyms.py:_to_open_mat_response — kept
    as a local copy rather than a shared import to avoid a circular
    dependency between the two endpoint modules over something this
    small."""
    rsvp_count = await repo.count_rsvps(open_mat.id)
    is_rsvped = False
    if current_user_id is not None:
        is_rsvped = (await repo.get_rsvp(open_mat.id, current_user_id)) is not None
    return OpenMatResponse(
        id=open_mat.id,
        gym_id=open_mat.gym_id,
        gym_name=open_mat.gym.name if open_mat.gym else "",
        title=open_mat.title,
        description=open_mat.description,
        is_recurring=open_mat.is_recurring,
        event_datetime=open_mat.event_datetime,
        recurrence_day=open_mat.recurrence_day,
        start_time=open_mat.start_time,
        end_time=open_mat.end_time,
        location=open_mat.location_override or (open_mat.gym.location if open_mat.gym else None),
        rsvp_count=rsvp_count,
        is_rsvped_by_me=is_rsvped,
        created_at=open_mat.created_at,
    )


@router.get("/", response_model=List[OpenMatResponse])
async def list_upcoming_open_mats(
    q: Optional[str] = Query(None, min_length=1),
    sport: Optional[str] = Query(None, description="Sport.slug offered by the gym, e.g. 'combat'"),
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=50),
    current_user: Optional[User] = Depends(get_optional_user),
    db: AsyncSession = Depends(get_db),
):
    """Upcoming open mats across all active gyms, soonest first. One-time
    events that already happened are hidden; weekly ones are always
    upcoming. `sport` matches the gym's offered sports."""
    repo = OpenMatRepository(db)
    now = datetime.now(timezone.utc)
    needle = q.lower() if q else None

    dated = []
    for om in await repo.list_candidates():
        nxt = next_open_mat_occurrence(om, now)
        if nxt is None:
            continue
        if sport and sport not in ((om.gym.sports if om.gym else None) or []):
            continue
        if needle:
            haystack = " ".join(filter(None, [
                om.title, om.description, om.location_override,
                om.gym.name if om.gym else None, om.gym.location if om.gym else None,
            ])).lower()
            if needle not in haystack:
                continue
        dated.append((nxt, om))

    dated.sort(key=lambda pair: (pair[0], pair[1].id))
    page = [om for _, om in dated[skip: skip + limit]]
    uid = current_user.id if current_user else None
    return [await _to_open_mat_response(om, repo, uid) for om in page]


@router.get("/{open_mat_id}", response_model=OpenMatResponse)
async def get_open_mat(
    open_mat_id: int,
    current_user: Optional[User] = Depends(get_optional_user),
    db: AsyncSession = Depends(get_db),
):
    """Public — no auth required, same as GET /gyms/{id} and GET
    /users/{username}. is_rsvped_by_me is False for anonymous viewers;
    with a valid token it reflects the caller's RSVP."""
    repo = OpenMatRepository(db)
    open_mat = await repo.get_with_gym(open_mat_id)
    if not open_mat:
        raise HTTPException(status_code=404, detail="Open mat not found")
    return await _to_open_mat_response(open_mat, repo, current_user.id if current_user else None)


@router.post("/{open_mat_id}/rsvp", response_model=OpenMatRSVPResponse, status_code=status.HTTP_201_CREATED)
async def rsvp_to_open_mat(
    open_mat_id: int,
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    repo = OpenMatRepository(db)
    open_mat = await repo.get_by_id(open_mat_id)
    if not open_mat:
        raise HTTPException(status_code=404, detail="Open mat not found")

    entry = await repo.rsvp(open_mat_id, current_user.id)
    if not entry:
        raise HTTPException(status_code=400, detail="Already RSVP'd to this open mat")
    await db.commit()

    entry = await repo.get_rsvp(open_mat_id, current_user.id)
    return entry


@router.delete("/{open_mat_id}/rsvp", status_code=status.HTTP_204_NO_CONTENT)
async def cancel_rsvp(
    open_mat_id: int,
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    repo = OpenMatRepository(db)
    cancelled = await repo.cancel_rsvp(open_mat_id, current_user.id)
    if not cancelled:
        raise HTTPException(status_code=400, detail="You haven't RSVP'd to this open mat")
    await db.commit()


@router.get("/{open_mat_id}/attendees", response_model=List[OpenMatRSVPResponse])
async def list_attendees(open_mat_id: int, db: AsyncSession = Depends(get_db)):
    repo = OpenMatRepository(db)
    open_mat = await repo.get_by_id(open_mat_id)
    if not open_mat:
        raise HTTPException(status_code=404, detail="Open mat not found")
    return await repo.list_rsvps(open_mat_id)


@router.delete("/{open_mat_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_open_mat(
    open_mat_id: int,
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    """Gym owner only — removes the open mat and its RSVPs."""
    repo = OpenMatRepository(db)
    open_mat = await repo.get_with_gym(open_mat_id)
    if not open_mat:
        raise HTTPException(status_code=404, detail="Open mat not found")
    if not open_mat.gym or open_mat.gym.owner_id != current_user.id:
        raise HTTPException(status_code=403, detail="Only the gym owner can delete its open mats")
    # ORM delete (not the bulk repo.delete) so RSVPs cascade on SQLite too.
    await db.delete(open_mat)
    await db.commit()
