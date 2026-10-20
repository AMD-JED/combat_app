from datetime import datetime, timedelta, timezone
from typing import Optional

_WEEKDAYS = {
    "monday": 0, "tuesday": 1, "wednesday": 2, "thursday": 3,
    "friday": 4, "saturday": 5, "sunday": 6,
}


def as_utc(dt: datetime) -> datetime:
    """SQLite hands timezone-aware columns back naive; PostgreSQL keeps the
    offset. Normalise both to aware-UTC so comparisons never raise."""
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def next_open_mat_occurrence(open_mat, now: datetime) -> Optional[datetime]:
    """Next start of an open mat as aware-UTC, or None if it is a one-time
    event that already happened.

    Recurring events carry only a weekday + wall-clock time and no timezone
    (known v7 simplification), so the weekday/time are read as UTC here;
    this is only used to order and to hide past events, never displayed.
    """
    if not open_mat.is_recurring:
        if open_mat.event_datetime is None:
            return None
        start = as_utc(open_mat.event_datetime)
        return start if start >= now else None

    target = _WEEKDAYS.get(open_mat.recurrence_day or "")
    if target is None or open_mat.start_time is None:
        return None
    days_ahead = (target - now.weekday()) % 7
    day = (now + timedelta(days=days_ahead)).date()
    candidate = datetime.combine(day, open_mat.start_time, tzinfo=timezone.utc)
    if candidate < now:
        candidate += timedelta(days=7)
    return candidate
