from datetime import datetime
from typing import List, Optional

from pydantic import BaseModel, Field, field_validator


class ProgramExerciseIn(BaseModel):
    name: str = Field(..., min_length=1, max_length=120)
    sets: Optional[int] = Field(None, ge=1, le=100)
    reps: Optional[str] = Field(None, max_length=40)
    rest_seconds: Optional[int] = Field(None, ge=0, le=3600)
    notes: Optional[str] = Field(None, max_length=500)
    video_url: Optional[str] = Field(None, max_length=500)

    @field_validator("video_url")
    @classmethod
    def _web_links_only(cls, v: Optional[str]) -> Optional[str]:
        if v and not v.lower().startswith(("http://", "https://")):
            raise ValueError("video_url must start with http:// or https://")
        return v or None

    model_config = {"from_attributes": True}


class ProgramDayIn(BaseModel):
    title: Optional[str] = Field(None, max_length=150)
    exercises: List[ProgramExerciseIn] = Field(..., min_length=1, max_length=30)


class ProgramCreate(BaseModel):
    title: str = Field(..., min_length=2, max_length=150)
    description: Optional[str] = Field(None, max_length=2000)


class ProgramUpdate(BaseModel):
    title: Optional[str] = Field(None, min_length=2, max_length=150)
    description: Optional[str] = Field(None, max_length=2000)
    is_published: Optional[bool] = None


class ProgramDayResponse(BaseModel):
    id: int
    week_number: int
    day_number: int
    title: Optional[str] = None
    exercises: List[ProgramExerciseIn]
    completed: bool = False


class ProgramSummary(BaseModel):
    id: int
    coach_id: int
    coach_name: str
    coach_username: str
    title: str
    description: Optional[str] = None
    is_published: bool
    weeks: int
    days_count: int
    completed_count: int
    is_enrolled: bool
    enrolled_count: int
    created_at: datetime


class ProgramDetail(ProgramSummary):
    days: List[ProgramDayResponse]
