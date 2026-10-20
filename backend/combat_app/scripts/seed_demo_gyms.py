"""
Demo data for the Search screen: 3 gyms, open mats and group sessions.
The app has no "create a gym" screen yet, so without this the Search tabs
stay empty. Safe to re-run: a gym whose name already exists is skipped.

The demo gyms are owned by an existing user (the one you pass, so you can
also manage them from Swagger as that user).

Run from inside combat_app (venv active):
    python -m scripts.seed_demo_gyms <username>
"""
import asyncio
import sys
from datetime import datetime, time, timedelta, timezone

from sqlalchemy import select

from app.core.database import AsyncSessionLocal
from app.models.group_session import GroupSession
from app.models.gym import Gym, GymMembership
from app.models.open_mat import OpenMat
from app.models.user import User


def _at(days: int, hour: int) -> datetime:
    base = datetime.now(timezone.utc) + timedelta(days=days)
    return base.replace(hour=hour, minute=0, second=0, microsecond=0)


GYMS = [
    {
        "name": "Atlas Combat Academy",
        "description": "Boxe, MMA et grappling. Coachs diplômés, tapis de 200 m².",
        "location": "Paris 11e",
        "sports": ["combat"],
        "open_mats": [
            {"title": "Open Mat Grappling", "is_recurring": True,
             "recurrence_day": "saturday", "start_time": time(10, 0), "end_time": time(12, 0)},
        ],
        "sessions": [
            {"title": "Sparring Hard", "category": "Sparring", "intensity": "intense",
             "starts_at": _at(2, 19), "duration_minutes": 90, "capacity": 12, "price_cents": 1500},
            {"title": "Technique & Drills", "category": "Technique", "intensity": "moderate",
             "starts_at": _at(4, 18), "duration_minutes": 60, "capacity": 20, "price_cents": None},
        ],
    },
    {
        "name": "Lyon Runners Club",
        "description": "Sorties longues et fractionné au parc de la Tête d'Or.",
        "location": "Lyon",
        "sports": ["running"],
        "open_mats": [
            {"title": "Footing libre du dimanche", "is_recurring": False, "event_datetime": _at(6, 9)},
        ],
        "sessions": [
            {"title": "Sortie longue 18 km", "category": "Sortie longue", "intensity": "moderate",
             "starts_at": _at(3, 8), "duration_minutes": 120, "capacity": 30, "price_cents": 0},
        ],
    },
    {
        "name": "Rive Gauche Football 5",
        "description": "Matchs 5v5 en salle, tous niveaux.",
        "location": "Paris 13e",
        "sports": ["football"],
        "open_mats": [],
        "sessions": [
            {"title": "Match 5v5", "category": "Match", "intensity": "intense",
             "starts_at": _at(1, 20), "duration_minutes": 60, "capacity": 10, "price_cents": 800},
        ],
    },
]


async def seed(username: str):
    async with AsyncSessionLocal() as db:
        owner = (await db.execute(select(User).where(User.username == username))).scalar_one_or_none()
        if owner is None:
            print(f"[!] utilisateur '{username}' introuvable")
            return
        for entry in GYMS:
            exists = (await db.execute(select(Gym).where(Gym.name == entry["name"]))).scalar_one_or_none()
            if exists:
                print(f"[=] '{entry['name']}' existe déjà, ignorée")
                continue
            gym = Gym(owner_id=owner.id, name=entry["name"], description=entry["description"],
                      location=entry["location"], sports=entry["sports"])
            db.add(gym)
            await db.flush()
            db.add(GymMembership(gym_id=gym.id, user_id=owner.id, role="owner"))
            for om in entry["open_mats"]:
                db.add(OpenMat(gym_id=gym.id, created_by=owner.id, **om))
            for s in entry["sessions"]:
                db.add(GroupSession(gym_id=gym.id, created_by=owner.id, coach_id=owner.id,
                                    sport=entry["sports"][0], **s))
            print(f"[+] '{entry['name']}' ajoutée")
        await db.commit()
    print("[OK] terminé")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: python -m scripts.seed_demo_gyms <username>")
    asyncio.run(seed(sys.argv[1]))
