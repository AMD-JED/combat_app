import enum
from typing import Optional

from pydantic import BaseModel, Field

from app.schemas.user import UserPublicResponse


class ReportTarget(str, enum.Enum):
    USER = "user"
    POST = "post"
    REEL = "reel"
    COMMENT = "comment"


class ReportReason(str, enum.Enum):
    SPAM = "spam"
    HARASSMENT = "harassment"
    INAPPROPRIATE = "inappropriate"
    FAKE = "fake"
    OTHER = "other"


class ReportCreate(BaseModel):
    target_type: ReportTarget
    target_id: int
    reason: ReportReason
    details: Optional[str] = Field(None, max_length=1000)


class FeedbackCategory(str, enum.Enum):
    BUG = "bug"
    IDEA = "idea"
    OTHER = "other"


class FeedbackCreate(BaseModel):
    category: FeedbackCategory = FeedbackCategory.OTHER
    message: str = Field(..., min_length=3, max_length=2000)
    rating: Optional[int] = Field(None, ge=1, le=5)
    app_version: Optional[str] = Field(None, max_length=30)
    platform: Optional[str] = Field(None, max_length=20)


class BlockedUserResponse(BaseModel):
    user: UserPublicResponse
