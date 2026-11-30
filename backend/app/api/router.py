"""Collects every endpoint under /api. All of them need the API key except /api/health,
which stays open so uptime checks and the deploy smoke test can see the server is up."""
from fastapi import APIRouter, Depends

from app.api import ask, contact, health, scam_check, understand
from app.core.auth import require_api_key

api_router = APIRouter(prefix="/api")
_protected = [Depends(require_api_key)]
api_router.include_router(understand.router, dependencies=_protected)
api_router.include_router(scam_check.router, dependencies=_protected)
api_router.include_router(contact.router, dependencies=_protected)
api_router.include_router(ask.router, dependencies=_protected)
api_router.include_router(health.router)
