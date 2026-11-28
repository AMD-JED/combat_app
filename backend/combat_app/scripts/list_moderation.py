"""
Read what testers sent: feedback and reports.

    python -m scripts.list_moderation              # feedback + open reports
    python -m scripts.list_moderation --reviewed 5 # mark report #5 as reviewed
    python -m scripts.list_moderation --ban 12     # deactivate user #12 (can't log in)
"""
import asyncio
import sys

from sqlalchemy import select

from app.core.database import AsyncSessionLocal
from app.models.moderation import Feedback, Report
from app.models.user import User


async def show():
    async with AsyncSessionLocal() as db:
        fbs = (await db.execute(select(Feedback).order_by(Feedback.id.desc()).limit(100))).scalars().all()
        print(f"== Feedback ({len(fbs)}) ==")
        for f in fbs:
            who = await db.get(User, f.user_id) if f.user_id else None
            stars = f" {f.rating}/5" if f.rating else ""
            print(f"#{f.id} [{f.category}{stars}] @{who.username if who else '?'} ({f.platform or '-'} {f.app_version or ''}): {f.message}")
        reps = (await db.execute(select(Report).where(Report.status == "open").order_by(Report.id.desc()))).scalars().all()
        print(f"\n== Reports ouverts ({len(reps)}) ==")
        for r in reps:
            print(f"#{r.id} {r.target_type} {r.target_id} — {r.reason} (par user {r.reporter_id}) {r.details or ''}")


async def reviewed(rid: int):
    async with AsyncSessionLocal() as db:
        r = await db.get(Report, rid)
        if r:
            r.status = "reviewed"
            await db.commit()
            print(f"[OK] report {rid} marqué traité")


async def ban(uid: int):
    async with AsyncSessionLocal() as db:
        u = await db.get(User, uid)
        if u:
            u.is_active = False
            await db.commit()
            print(f"[OK] @{u.username} désactivé")


if __name__ == "__main__":
    if "--reviewed" in sys.argv:
        asyncio.run(reviewed(int(sys.argv[sys.argv.index("--reviewed") + 1])))
    elif "--ban" in sys.argv:
        asyncio.run(ban(int(sys.argv[sys.argv.index("--ban") + 1])))
    else:
        asyncio.run(show())
