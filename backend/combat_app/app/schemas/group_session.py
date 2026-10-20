import enum
from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class Intensity(str, enum.Enum):
    LOW = "low"
    MODERATE = "moderate"
    INTENSE = "intense"
    ELITE = "elite"


class GroupSessionCreate(BaseModel):
    title: str = Field(..., min_length=2, max_length=150)
    category: Optional[str] = Field(None, max_length=60)
    description: Optional[str] = Field(None, max_length=2000)
    sport: Optional[str] = Field(None, max_length=50, description="Sport.slug; omit to inherit the gym's sports")
    starts_at: datetime
    duration_minutes: int = Field(60, ge=15, le=480)
    intensity: Intensity = Intensity.MODERATE
    capacity: int = Field(..., ge=1, le=500)
    price_cents: Optional[int] = Field(None, ge=0)
    currency: str = Field("EUR", min_length=3, max_length=3)
    coach_id: Optional[int] = Field(None, description="Must be a member of the gym; defaults to the creator")
    location_override: Optional[str] = Field(None, max_length=200)


class GroupSessionResponse(BaseModel):
    """Built explicitly at the endpoint layer (gym name, coach, counts and
    is_enrolled_by_me are computed, not plain ORM attributes)."""
    id: int
    gym_id: int
    gym_name: str
    title: str
    category: Optional[str] = None
    description: Optional[str] = None
    sport: Optional[str] = None
    starts_at: datetime
    duration_minutes: int
    intensity: Intensity
    capacity: int
    enrolled_count: int
    slots_left: int
    price_cents: Optional[int] = None
    currency: str
    coach_id: Optional[int] = None
    coach_name: Optional[str] = None
    coach_username: Optional[str] = None
    coach_avatar_url: Optional[str] = None
    location: Optional[str] = None  # location_override or gym.location
    is_enrolled_by_me: bool
    created_at: datetime
