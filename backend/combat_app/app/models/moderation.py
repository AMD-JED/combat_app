"""
v17 — Moderation + tester feedback (needed before real athletes use the app).

- UserBlock: `blocker_id` no longer sees / can't be contacted by `blocked_id`
  (see ModerationRepository.hidden_user_ids for the enforcement points).
- Report: a user flags a user / post / reel / comment. `target_type` is a
  plain VARCHAR (same convention as notification.type) so a new target kind
  is a Python-only change. Nothing is auto-removed: reports are reviewed by
  the operator (scripts/list_moderation.py).
- Feedback: free-text opinion sent from inside the app by testers.
"""
from sqlalchemy import (
    Column, DateTime, ForeignKey, Integer, String, Text, UniqueConstraint, func,
)

from app.core.database import Base


class UserBlock(Base):
    __tablename__ = "user_blocks"
    __table_args__ = (UniqueConstraint("blocker_id", "blocked_id", name="uq_user_blocks_pair"),)

    id = Column(Integer, primary_key=True, index=True)
    blocker_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    blocked_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Report(Base):
    __tablename__ = "reports"

    id = Column(Integer, primary_key=True, index=True)
    reporter_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    # user | post | reel | comment
    target_type = Column(String(20), nullable=False, index=True)
    target_id = Column(Integer, nullable=False)
    # spam | harassment | inappropriate | fake | other
    reason = Column(String(20), nullable=False)
    details = Column(Text, nullable=True)
    status = Column(String(20), nullable=False, default="open", index=True)  # open | reviewed
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Feedback(Base):
    __tablename__ = "feedback"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True)
    category = Column(String(20), nullable=False)  # bug | idea | other
    message = Column(Text, nullable=False)
    rating = Column(Integer, nullable=True)  # 1..5
    app_version = Column(String(30), nullable=True)
    platform = Column(String(20), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
