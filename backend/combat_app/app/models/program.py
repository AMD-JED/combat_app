"""
v19 — Coach training programs.

A Program belongs to one coach and is laid out as weeks -> days -> exercises.
Only the coach's followers can read a published program and enrol in it
(free for now: there is deliberately no price column until payments exist).
Progress is tracked per day.
"""
from sqlalchemy import (
    Boolean, Column, DateTime, ForeignKey, Integer, String, Text,
    UniqueConstraint, func,
)
from sqlalchemy.orm import relationship

from app.core.database import Base


class Program(Base):
    __tablename__ = "programs"

    id = Column(Integer, primary_key=True, index=True)
    coach_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    title = Column(String(150), nullable=False)
    description = Column(Text, nullable=True)
    is_published = Column(Boolean, nullable=False, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    # selectin everywhere: lazy loading is not available in async code.
    coach = relationship("User", lazy="selectin")
    days = relationship(
        "ProgramDay", cascade="all, delete-orphan", lazy="selectin",
        order_by="(ProgramDay.week_number, ProgramDay.day_number)",
    )
    enrollments = relationship("ProgramEnrollment", cascade="all, delete-orphan", lazy="selectin")


class ProgramDay(Base):
    __tablename__ = "program_days"
    __table_args__ = (
        UniqueConstraint("program_id", "week_number", "day_number", name="uq_program_day"),
    )

    id = Column(Integer, primary_key=True, index=True)
    program_id = Column(Integer, ForeignKey("programs.id", ondelete="CASCADE"), nullable=False, index=True)
    week_number = Column(Integer, nullable=False)
    day_number = Column(Integer, nullable=False)
    title = Column(String(150), nullable=True)

    exercises = relationship(
        "ProgramExercise", cascade="all, delete-orphan", lazy="selectin",
        order_by="ProgramExercise.position",
    )
    completions = relationship("ProgramDayCompletion", cascade="all, delete-orphan", lazy="selectin")


class ProgramExercise(Base):
    __tablename__ = "program_exercises"

    id = Column(Integer, primary_key=True, index=True)
    day_id = Column(Integer, ForeignKey("program_days.id", ondelete="CASCADE"), nullable=False, index=True)
    position = Column(Integer, nullable=False)
    name = Column(String(120), nullable=False)
    sets = Column(Integer, nullable=True)
    reps = Column(String(40), nullable=True)  # free text: "8-10", "3 min"
    rest_seconds = Column(Integer, nullable=True)
    notes = Column(String(500), nullable=True)
    video_url = Column(String(500), nullable=True)


class ProgramEnrollment(Base):
    __tablename__ = "program_enrollments"
    __table_args__ = (UniqueConstraint("program_id", "user_id", name="uq_program_user"),)

    id = Column(Integer, primary_key=True, index=True)
    program_id = Column(Integer, ForeignKey("programs.id", ondelete="CASCADE"), nullable=False, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class ProgramDayCompletion(Base):
    __tablename__ = "program_day_completions"
    __table_args__ = (UniqueConstraint("day_id", "user_id", name="uq_program_day_user"),)

    id = Column(Integer, primary_key=True, index=True)
    day_id = Column(Integer, ForeignKey("program_days.id", ondelete="CASCADE"), nullable=False, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    completed_at = Column(DateTime(timezone=True), server_default=func.now())
