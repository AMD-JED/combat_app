"""
v12 — Group training sessions ("séances collectives").

A GroupSession is a scheduled, capacity-limited class run by a Gym
(e.g. "Sparring Hard — Thursday 19:00, 20 spots, coach X"). It differs
from an OpenMat (free-form mat time, RSVP with no cap): it has a fixed
start, a duration, an intensity, a capacity and an optional price, and
enrolling is refused once it is full.

`intensity` is a plain indexed VARCHAR (same convention as GymMembership.role)
validated at the schema layer (app/schemas/group_session.py:Intensity), so
adding a level never needs an ALTER TYPE migration.

`price_cents` is nullable: NULL means "not specified / free". The currency
is stored beside it so the app never has to guess.
"""
from sqlalchemy import (
    Column,
    Integer,
    String,
    Text,
    ForeignKey,
    DateTime,
    func,
    UniqueConstraint,
)
from sqlalchemy.orm import relationship

from app.core.database import Base


class GroupSession(Base):
    __tablename__ = "group_sessions"

    id = Column(Integer, primary_key=True, index=True)
    gym_id = Column(Integer, ForeignKey("gyms.id", ondelete="CASCADE"), nullable=False, index=True)
    created_by = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    coach_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True)

    title = Column(String(150), nullable=False)
    category = Column(String(60), nullable=True)  # free text: "Technique & Drills", "Sortie longue"...
    description = Column(Text, nullable=True)
    sport = Column(String(50), nullable=True, index=True)  # Sport.slug; NULL -> use the gym's sports

    starts_at = Column(DateTime(timezone=True), nullable=False, index=True)
    duration_minutes = Column(Integer, nullable=False, default=60)
    intensity = Column(String(20), nullable=False, default="moderate", index=True)
    capacity = Column(Integer, nullable=False)

    price_cents = Column(Integer, nullable=True)
    currency = Column(String(3), nullable=False, default="EUR")

    location_override = Column(String(200), nullable=True)

    created_at = Column(DateTime(timezone=True), server_default=func.now())

    gym = relationship("Gym")
    coach = relationship("User", foreign_keys=[coach_id])
    creator = relationship("User", foreign_keys=[created_by])
    enrollments = relationship(
        "GroupSessionEnrollment", back_populates="session", cascade="all, delete-orphan"
    )

    def __repr__(self) -> str:
        return f"<GroupSession {self.title!r} gym={self.gym_id}>"


class GroupSessionEnrollment(Base):
    __tablename__ = "group_session_enrollments"
    __table_args__ = (UniqueConstraint("session_id", "user_id", name="uq_group_session_user"),)

    id = Column(Integer, primary_key=True, index=True)
    session_id = Column(
        Integer, ForeignKey("group_sessions.id", ondelete="CASCADE"), nullable=False, index=True
    )
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    session = relationship("GroupSession", back_populates="enrollments")
    user = relationship("User", foreign_keys=[user_id])
