from fastapi import FastAPI , Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from contextlib import asynccontextmanager
from pathlib import Path
import os

from app.core.config import settings
from app.core.database import engine, Base
from app.api.v1.router import api_router
from app.services.connection_manager import manager
from app.services import reminder_scheduler

# Import all models so SQLAlchemy registers them
from app.models import user, post, exercise, message  # noqa: F401

from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.util import get_remote_address
from slowapi.errors import RateLimitExceeded


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Startup
    if settings.DEBUG:
        # In production, use Alembic migrations instead
        async with engine.begin() as conn:
            await conn.run_sync(Base.metadata.create_all)
    await manager.startup()        # Connect Redis pub/sub
    reminder_scheduler.start()     # v10 — per-minute session reminder tick
    print(f"[OK] {settings.APP_NAME} v{settings.APP_VERSION} is running!")
    yield
    # Shutdown
    reminder_scheduler.shutdown()
    await manager.shutdown()
    await engine.dispose()
    print("[BYE] Server shutting down...")


app = FastAPI(
    title=settings.APP_NAME,
    version=settings.APP_VERSION,
    description="A professional social network for combat sports athletes.",
    lifespan=lifespan,
    docs_url="/docs",
    redoc_url="/redoc",
)


limiter = Limiter(key_func=get_remote_address)
app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)


app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.ALLOWED_ORIGINS,
    allow_origin_regex=r"http://.*",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

@app.middleware("http")
async def add_security_headers(request: Request, call_next):
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Strict-Transport-Security"] = "max-age=63072000; includeSubDomains"
    return response


app.include_router(api_router)

# Flutter web build (present in the deployed image, absent in local dev).
WEB_DIR = Path(os.getenv("WEB_DIR") or Path(__file__).resolve().parent.parent / "web")
SERVE_WEB = (WEB_DIR / "index.html").is_file()


@app.get("/health", tags=["Health"])
async def health_check():
    return {"status": "healthy"}


class WebApp(StaticFiles):
    """Static files that the browser revalidates, so a new deploy shows up
    (Flutter's main.dart.js keeps the same name between builds)."""

    def file_response(self, *args, **kwargs):
        response = super().file_response(*args, **kwargs)
        response.headers["Cache-Control"] = "no-cache"
        return response


if SERVE_WEB:
    # Mounted last: the API, /docs and /health keep priority.
    app.mount("/", WebApp(directory=WEB_DIR, html=True), name="web")
else:

    @app.get("/", tags=["Health"])
    async def root():
        return {
            "app": settings.APP_NAME,
            "version": settings.APP_VERSION,
            "status": "operational",
            "docs": "/docs",
        }


