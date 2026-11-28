"""
Demo data for the first tester release, so a new tester does not open an
EMPTY app: 8 demo athletes (combat profiles that match each other for
sparring suggestions), follows, a few posts, then the demo gyms.

Demo accounts: demo_<name>@example.com, password = $DEMO_PASSWORD
(default "Demo12345"). They are real rows, so delete them when the test
is over:  python -m scripts.seed_demo_data --remove

Safe to re-run (existing demo users are skipped).

    python -m scripts.seed_demo_data            # add
    python -m scripts.seed_demo_data --remove   # delete demo users
"""
import asyncio
import os
import sys

from sqlalchemy import delete, select

from app.core.database import AsyncSessionLocal
from app.core.security import hash_password
from app.models.message import Conversation, Message
from app.models.post import Comment, Post, PostReaction, PostType
from app.models.sport import Sport, UserSportProfile
from app.models.user import SportType, User, WeightClass, follows
from app.schemas.sport import validate_sport_attributes
from scripts import seed_demo_gyms, seed_sports

PASSWORD = os.environ.get("DEMO_PASSWORD", "Demo12345")

ATHLETES = [
    # username, full name, discipline, weight class, belt, gym, city, bio
    ("amine_bjj", "Amine Benali", "BJJ", "Lightweight", "Blue Belt", "Atlas Combat Academy", "Paris", "BJJ depuis 3 ans. Toujours partant pour du roulage."),
    ("karim_mma", "Karim Haddad", "MMA", "Welterweight", "Purple Belt", "Atlas Combat Academy", "Paris", "MMA amateur, recherche des partenaires de sparring."),
    ("sofia_box", "Sofia Marin", "Boxing", "Featherweight", "Amateur", "Atlas Combat Academy", "Paris", "Boxe anglaise, 2 compétitions."),
    ("yanis_muay", "Yanis Cherif", "Muay Thai", "Middleweight", "Khan 3", "Thai Spirit Gym", "Lyon", "Muay thai et clinch."),
    ("lea_judo", "Léa Fontaine", "Judo", "Bantamweight", "Black Belt", "Dojo Lyon Est", "Lyon", "Ceinture noire, coach des jeunes."),
    ("omar_bjj", "Omar Slimani", "BJJ", "Lightweight", "Blue Belt", "Rive Gauche Grappling", "Paris", "Compétiteur BJJ, nogi et gi."),
    ("hugo_kick", "Hugo Lambert", "Kickboxing", "Welterweight", "Amateur", "Thai Spirit Gym", "Lyon", "Kickboxing, cardio et technique."),
    ("nadia_mma", "Nadia Berkani", "MMA", "Flyweight", "Amateur", "Atlas Combat Academy", "Paris", "MMA, objectif premier combat amateur."),
]

POSTS = [
    ("amine_bjj", "Belle séance de roulage ce soir, enfin une passe de garde propre 💪", "#BJJ,#Training"),
    ("karim_mma", "Cherche un partenaire de sparring niveau intermédiaire, poids -77 kg, Paris.", "#MMA,#Sparring"),
    ("sofia_box", "3 rounds de shadow + sac, la routine du matin.", "#Boxing,#Training"),
    ("yanis_muay", "Open Mat de samedi : qui vient ?", "#MuayThai,#OpenMat"),
    ("lea_judo", "Rappel : la technique avant la force. Travaillez vos déplacements.", "#Judo,#Tips"),
    ("omar_bjj", "Premier tournoi de la saison dans 3 semaines, la prépa commence.", "#BJJ,#Competition"),
]


async def add():
    await seed_sports.seed()
    async with AsyncSessionLocal() as db:
        combat = (await db.execute(select(Sport).where(Sport.slug == "combat"))).scalar_one()
        users = {}
        for username, full, disc, wc, belt, gym, city, bio in ATHLETES:
            email = f"demo_{username}@example.com"
            u = (await db.execute(select(User).where(User.email == email))).scalar_one_or_none()
            if u is None:
                u = User(
                    email=email, username=username, full_name=full,
                    hashed_password=hash_password(PASSWORD),
                    sport_type=SportType(disc), weight_class=WeightClass(wc),
                    belt_rank=belt, gym_affiliation=gym, location=city, bio=bio,
                    is_active=True, is_verified=True,
                )
                db.add(u)
                await db.flush()
                attrs = validate_sport_attributes("combat", {
                    "discipline": disc, "weight_class": wc, "belt_rank": belt,
                    "gym_affiliation": gym,
                })
                db.add(UserSportProfile(user_id=u.id, sport_id=combat.id, is_primary=True, attributes=attrs))
                print(f"[+] {username}")
            else:
                print(f"[=] {username} existe déjà")
            users[username] = u
        await db.flush()

        existing = set(
            (r[0], r[1]) for r in (await db.execute(select(follows.c.follower_id, follows.c.followed_id))).all()
        )
        ids = [u.id for u in users.values()]
        for a in ids:
            for b in ids:
                if a != b and (a, b) not in existing:
                    await db.execute(follows.insert().values(follower_id=a, followed_id=b))

        for username, content, tags in POSTS:
            u = users[username]
            has = (await db.execute(
                select(Post).where(Post.author_id == u.id, Post.content == content)
            )).scalar_one_or_none()
            if has is None:
                db.add(Post(author_id=u.id, content=content, tags=tags, post_type=PostType.TEXT))
        await db.commit()

    await seed_demo_gyms.seed("amine_bjj")
    print(f"[OK] comptes démo : demo_<nom>@example.com / {PASSWORD}")


async def remove():
    async with AsyncSessionLocal() as db:
        rows = (await db.execute(select(User).where(User.email.like("demo\\_%@example.com", escape="\\")))).scalars().all()
        ids = [u.id for u in rows]
        if ids:
            # Tables whose user FK has no ON DELETE: clear them first so the
            # delete also works on PostgreSQL (testers may have chatted/commented).
            convs = select(Conversation.id).where(
                Conversation.user_1_id.in_(ids) | Conversation.user_2_id.in_(ids))
            await db.execute(delete(Message).where(Message.conversation_id.in_(convs)))
            await db.execute(delete(Conversation).where(
                Conversation.user_1_id.in_(ids) | Conversation.user_2_id.in_(ids)))
            await db.execute(delete(Comment).where(Comment.author_id.in_(ids)))
            await db.execute(delete(PostReaction).where(PostReaction.user_id.in_(ids)))
        for u in rows:
            await db.execute(delete(follows).where((follows.c.follower_id == u.id) | (follows.c.followed_id == u.id)))
            await db.delete(u)
            print(f"[-] {u.username}")
        await db.commit()
    print("[OK] comptes démo supprimés (les salles de démo restent, sans propriétaire)")


if __name__ == "__main__":
    asyncio.run(remove() if "--remove" in sys.argv else add())
