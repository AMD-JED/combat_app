"""Coach training programs (v19). See app/models/program.py."""
from enum import Enum
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Path, Query, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_active_user
from app.models.program import (
    Program, ProgramDay, ProgramDayCompletion, ProgramEnrollment, ProgramExercise,
)
from app.models.user import User
from app.repositories.moderation_repository import ModerationRepository
from app.repositories.program_repository import ProgramRepository
from app.schemas.program import (
    ProgramCreate, ProgramDayIn, ProgramDayResponse, ProgramDetail,
    ProgramExerciseIn, ProgramSummary, ProgramUpdate,
)

router = APIRouter(prefix="/programs", tags=["Programs"])

WeekNumber = Path(..., ge=1, le=52)
DayNumber = Path(..., ge=1, le=7)


class Scope(str, Enum):
    FOLLOWING = "following"
    ENROLLED = "enrolled"
    MINE = "mine"


def _summary(p: Program, user_id: int) -> dict:
    return dict(
        id=p.id,
        coach_id=p.coach_id,
        coach_name=p.coach.full_name,
        coach_username=p.coach.username,
        title=p.title,
        description=p.description,
        is_published=p.is_published,
        weeks=max((d.week_number for d in p.days), default=0),
        days_count=len(p.days),
        completed_count=sum(1 for d in p.days for c in d.completions if c.user_id == user_id),
        is_enrolled=any(e.user_id == user_id for e in p.enrollments),
        enrolled_count=len(p.enrollments),
        created_at=p.created_at,
    )


def _detail(p: Program, user_id: int) -> ProgramDetail:
    days = [
        ProgramDayResponse(
            id=d.id,
            week_number=d.week_number,
            day_number=d.day_number,
            title=d.title,
            exercises=[ProgramExerciseIn.model_validate(e) for e in d.exercises],
            completed=any(c.user_id == user_id for c in d.completions),
        )
        for d in p.days
    ]
    return ProgramDetail(**_summary(p, user_id), days=days)


async def _readable(repo: ProgramRepository, program_id: int, user: User) -> Program:
    """The coach, or a follower of the coach when published. 404 otherwise, so
    that drafts and other people's programs are not revealed."""
    program = await repo.get_full(program_id)
    if program and program.coach_id == user.id:
        return program
    if (
        program
        and program.is_published
        and await repo.follows_coach(user.id, program.coach_id)
        and not await ModerationRepository(repo.db).is_blocked_either_way(user.id, program.coach_id)
    ):
        return program
    raise HTTPException(status_code=404, detail="Program not found")


async def _owned(repo: ProgramRepository, program_id: int, user: User) -> Program:
    program = await _readable(repo, program_id, user)
    if program.coach_id != user.id:
        raise HTTPException(status_code=403, detail="Only the coach can edit this program")
    return program


async def _saved(repo: ProgramRepository, program_id: int, user_id: int) -> ProgramDetail:
    await repo.db.commit()
    return _detail(await repo.get_full(program_id), user_id)


@router.get("/", response_model=List[ProgramSummary])
async def list_programs(
    scope: Scope = Scope.FOLLOWING,
    coach_id: Optional[int] = Query(None),
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    repo = ProgramRepository(db)
    if scope == Scope.MINE:
        programs = await repo.list_own(user.id)
    else:
        programs = await repo.list_visible(user.id, coach_id, scope == Scope.ENROLLED)
        hidden = await ModerationRepository(db).hidden_user_ids(user.id)
        programs = [p for p in programs if p.coach_id not in hidden]
    return [ProgramSummary(**_summary(p, user.id)) for p in programs]


@router.post("/", response_model=ProgramDetail, status_code=status.HTTP_201_CREATED)
async def create_program(
    data: ProgramCreate,
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    if not user.is_coach:
        raise HTTPException(status_code=403, detail="Only coaches can create programs")
    repo = ProgramRepository(db)
    program = Program(coach_id=user.id, title=data.title, description=data.description)
    db.add(program)
    await db.flush()
    return await _saved(repo, program.id, user.id)


@router.get("/{program_id}", response_model=ProgramDetail)
async def get_program(
    program_id: int,
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    return _detail(await _readable(ProgramRepository(db), program_id, user), user.id)


@router.patch("/{program_id}", response_model=ProgramDetail)
async def update_program(
    program_id: int,
    data: ProgramUpdate,
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    repo = ProgramRepository(db)
    program = await _owned(repo, program_id, user)
    changes = data.model_dump(exclude_unset=True)
    if changes.get("is_published") and not program.days:
        raise HTTPException(status_code=400, detail="Add at least one day before publishing")
    for key, value in changes.items():
        if value is None and key != "description":
            continue
        setattr(program, key, value)
    return await _saved(repo, program_id, user.id)


@router.delete("/{program_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_program(
    program_id: int,
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    program = await _owned(ProgramRepository(db), program_id, user)
    await db.delete(program)  # ORM delete so children cascade on SQLite too
    await db.commit()


@router.put("/{program_id}/days/{week}/{day}", response_model=ProgramDetail)
async def save_day(
    program_id: int,
    data: ProgramDayIn,
    week: int = WeekNumber,
    day: int = DayNumber,
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    """Create or replace one day. The day row is kept when it already exists,
    so athletes' completion marks survive an edit."""
    repo = ProgramRepository(db)
    program = await _owned(repo, program_id, user)
    exercises = [
        ProgramExercise(position=i, **e.model_dump()) for i, e in enumerate(data.exercises)
    ]
    existing = next(
        (d for d in program.days if d.week_number == week and d.day_number == day), None
    )
    if existing:
        existing.title = data.title
        existing.exercises = exercises
    else:
        program.days.append(
            ProgramDay(week_number=week, day_number=day, title=data.title,
                       exercises=exercises, completions=[])
        )
    return await _saved(repo, program_id, user.id)


@router.delete("/{program_id}/days/{week}/{day}", response_model=ProgramDetail)
async def delete_day(
    program_id: int,
    week: int = WeekNumber,
    day: int = DayNumber,
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    repo = ProgramRepository(db)
    program = await _owned(repo, program_id, user)
    existing = next(
        (d for d in program.days if d.week_number == week and d.day_number == day), None
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Day not found")
    program.days.remove(existing)
    if not program.days:
        program.is_published = False  # an empty program cannot stay published
    return await _saved(repo, program_id, user.id)


@router.post("/{program_id}/enroll", response_model=ProgramDetail, status_code=status.HTTP_201_CREATED)
async def enroll(
    program_id: int,
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    repo = ProgramRepository(db)
    program = await _readable(repo, program_id, user)
    if program.coach_id == user.id:
        raise HTTPException(status_code=400, detail="You cannot enrol in your own program")
    if any(e.user_id == user.id for e in program.enrollments):
        raise HTTPException(status_code=400, detail="Already enrolled")
    program.enrollments.append(ProgramEnrollment(user_id=user.id))
    return await _saved(repo, program_id, user.id)


@router.delete("/{program_id}/enroll", response_model=ProgramDetail)
async def leave(
    program_id: int,
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    repo = ProgramRepository(db)
    program = await _readable(repo, program_id, user)
    entry = next((e for e in program.enrollments if e.user_id == user.id), None)
    if not entry:
        raise HTTPException(status_code=400, detail="You are not enrolled")
    program.enrollments.remove(entry)
    return await _saved(repo, program_id, user.id)


async def _set_completed(program_id: int, day_id: int, user: User, db: AsyncSession, done: bool):
    repo = ProgramRepository(db)
    program = await _readable(repo, program_id, user)
    if not any(e.user_id == user.id for e in program.enrollments):
        raise HTTPException(status_code=403, detail="Enrol in the program first")
    day = next((d for d in program.days if d.id == day_id), None)
    if not day:
        raise HTTPException(status_code=404, detail="Day not found")
    mark = next((c for c in day.completions if c.user_id == user.id), None)
    if done and not mark:
        day.completions.append(ProgramDayCompletion(user_id=user.id))
    elif not done and mark:
        day.completions.remove(mark)
    return await _saved(repo, program_id, user.id)


@router.post("/{program_id}/days/{day_id}/complete", response_model=ProgramDetail)
async def complete_day(
    program_id: int, day_id: int,
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    return await _set_completed(program_id, day_id, user, db, True)


@router.delete("/{program_id}/days/{day_id}/complete", response_model=ProgramDetail)
async def uncomplete_day(
    program_id: int, day_id: int,
    user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    return await _set_completed(program_id, day_id, user, db, False)
