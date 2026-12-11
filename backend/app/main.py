import logging
from contextlib import asynccontextmanager
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from slowapi import _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.middleware import SlowAPIMiddleware
from .api.routes import auth, backup, expenses, invoices, restore, storage, sync, vehicles
from .core.config import get_settings
from .core.dependencies import limiter
from .database.connection import Base, engine

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("quickbill")


@asynccontextmanager
async def lifespan(_app: FastAPI):
    # Ensure schema exists in dev/test; production uses Alembic & Supabase SQL migrations
    Base.metadata.create_all(bind=engine)
    logger.info("QuickBill API initialized.")
    yield


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(
        title="QuickBill API",
        version="1.0.0",
        description="Vehicle Billing & Fleet Management Backend API (FastAPI + Supabase PostgreSQL & Storage)",
        docs_url="/docs",
        redoc_url="/redoc",
        lifespan=lifespan,
    )

    app.state.limiter = limiter
    app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)
    app.add_middleware(SlowAPIMiddleware)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.exception_handler(Exception)
    async def unhandled_exception_handler(_request: Request, exc: Exception):
        logger.exception("Unhandled server error: %s", exc)
        return JSONResponse(
            status_code=500,
            content={"detail": "Internal server error."},
        )

    @app.get("/health", tags=["Health"])
    def health():
        uses_supabase_storage = bool(
            (settings.supabase_url or "").strip()
            and (settings.supabase_service_role_key or "").strip()
        )
        return {
            "status": "ok",
            "service": settings.app_name,
            "storage_backend": "supabase" if uses_supabase_storage else "local_fallback",
        }

    app.include_router(auth.router)
    app.include_router(vehicles.router)
    app.include_router(invoices.router)
    app.include_router(expenses.router)
    app.include_router(sync.router)
    app.include_router(backup.router)
    app.include_router(restore.router)
    app.include_router(storage.router)

    return app


app = create_app()
