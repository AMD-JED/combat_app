from fastapi import APIRouter
from app.api.v1.endpoints import (
    auth, users, posts, exercises, uploads, messages, sports, sparring,
    gyms, open_mats, search, training, ai_coach, stories, highlights, reels,
    notifications, reminders, group_sessions, moderation, programs,
)

api_router = APIRouter(prefix="/api/v1")

api_router.include_router(auth.router)
api_router.include_router(users.router)
api_router.include_router(posts.router)
api_router.include_router(exercises.router)
api_router.include_router(uploads.router)
api_router.include_router(messages.router)
api_router.include_router(sports.router)
api_router.include_router(sparring.router)
api_router.include_router(gyms.router)
api_router.include_router(open_mats.router)
api_router.include_router(group_sessions.router)
api_router.include_router(search.router)
api_router.include_router(training.router)
api_router.include_router(ai_coach.router)
api_router.include_router(stories.router)
api_router.include_router(highlights.router)
api_router.include_router(reels.router)
api_router.include_router(notifications.router)
api_router.include_router(reminders.router)
api_router.include_router(moderation.router)
api_router.include_router(programs.router)
