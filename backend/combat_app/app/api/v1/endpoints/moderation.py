"""v17 — block / report / in-app feedback."""
from typing import List

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_active_user
from app.models.moderation import Report  # noqa: F401  (table registration)
from app.models.post import Comment, Post
from app.models.reel import Reel
from app.models.user import User
from app.repositories.moderation_repository import ModerationRepository
from app.repositories.user_repository import UserRepository
from app.schemas.moderation import FeedbackCreate, ReportCreate, ReportTarget
from app.schemas.user import UserPublicResponse

router = APIRouter(tags=["Moderation"])


@router.get("/blocks", response_model=List[UserPublicResponse])
async def list_blocked(
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    return await ModerationRepository(db).list_blocked_users(current_user.id)


@router.post("/blocks/{user_id}", status_code=status.HTTP_201_CREATED)
async def block_user(
    user_id: int,
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    if user_id == current_user.id:
        raise HTTPException(status_code=400, detail="You cannot block yourself")
    if not await UserRepository(db).get_by_id(user_id):
        raise HTTPException(status_code=404, detail="User not found")
    await ModerationRepository(db).block(current_user.id, user_id)
    await db.commit()
    return {"detail": "User blocked", "user_id": user_id}


@router.delete("/blocks/{user_id}", status_code=status.HTTP_204_NO_CONTENT)
async def unblock_user(
    user_id: int,
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    await ModerationRepository(db).unblock(current_user.id, user_id)
    await db.commit()


_MODELS = {
    ReportTarget.USER: User,
    ReportTarget.POST: Post,
    ReportTarget.REEL: Reel,
    ReportTarget.COMMENT: Comment,
}


@router.post("/reports", status_code=status.HTTP_201_CREATED)
async def create_report(
    payload: ReportCreate,
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    target = await db.get(_MODELS[payload.target_type], payload.target_id)
    if target is None:
        raise HTTPException(status_code=404, detail="Reported item not found")
    if payload.target_type == ReportTarget.USER and payload.target_id == current_user.id:
        raise HTTPException(status_code=400, detail="You cannot report yourself")
    await ModerationRepository(db).create_report(
        current_user.id,
        target_type=payload.target_type.value,
        target_id=payload.target_id,
        reason=payload.reason.value,
        details=payload.details,
    )
    await db.commit()
    return {"detail": "Report received"}


@router.post("/feedback", status_code=status.HTTP_201_CREATED)
async def send_feedback(
    payload: FeedbackCreate,
    current_user: User = Depends(get_current_active_user),
    db: AsyncSession = Depends(get_db),
):
    await ModerationRepository(db).create_feedback(
        current_user.id,
        category=payload.category.value,
        message=payload.message.strip(),
        rating=payload.rating,
        app_version=payload.app_version,
        platform=payload.platform,
    )
    await db.commit()
    return {"detail": "Thank you for your feedback"}
