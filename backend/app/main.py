"""FastAPI entry point: `uvicorn app.main:app --host 0.0.0.0 --port 8000` (run from backend/)."""
from __future__ import annotations

import logging
import os
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import FileResponse, HTMLResponse, JSONResponse
from fastapi.staticfiles import StaticFiles

from app.api.router import api_router
from app.core.config import Settings, get_settings
from app.core.dependencies import warm_up
from app.core.exceptions import AppError
from app.core.security import apply_security
from app.schemas.error import ErrorResponseDTO

logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO").upper(),
                    format="%(asctime)s %(levelname)s %(name)s: %(message)s")
log = logging.getLogger("app")

_PLACEHOLDER_PAGE = """<!doctype html><html lang="hi"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>Digital Saathi</title>
<style>body{font-family:system-ui,sans-serif;max-width:640px;margin:48px auto;padding:0 20px;line-height:1.5}
code{background:#f2f2f2;padding:2px 6px;border-radius:4px}</style></head><body>
<h1>Digital Saathi</h1><p>The backend is running. The Flutter web app has not been added yet
(run <code>scripts/build_web.sh</code>).</p>
<p>Try the API: <a href="/docs">/docs</a> &middot; <a href="/api/health">/api/health</a></p></body></html>"""


@asynccontextmanager
async def lifespan(_: FastAPI):
    warm_up()             # build services once (loads the intent model) before serving
    yield


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    app = FastAPI(title=settings.app_name, version=settings.version, lifespan=lifespan)
    app.state.settings = settings          # read by core/auth.require_api_key
    if not settings.api_keys:
        log.warning("API_KEYS is not set: /api/* is open to anyone (fine locally, not when deployed)")
    apply_security(app, settings)
    app.include_router(api_router)
    _register_error_handlers(app)
    _register_static(app, settings)
    return app


def _register_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def on_app_error(_: Request, exc: AppError):
        log.warning("%s: %s", exc.error, exc.detail)
        body = ErrorResponseDTO(error=exc.error, detail=exc.detail, field=exc.field)
        return JSONResponse(status_code=exc.status_code, content=body.model_dump())

    @app.exception_handler(RequestValidationError)
    async def on_validation_error(_: Request, exc: RequestValidationError):
        first = exc.errors()[0] if exc.errors() else {}
        loc = [str(p) for p in first.get("loc", []) if p != "body"]
        field = ".".join(loc) or None
        detail = f"{field}: {first.get('msg', 'invalid value')}" if field else first.get("msg", "invalid request")
        log.warning("validation_error: %s", detail)
        body = ErrorResponseDTO(error="validation_error", detail=detail, field=field)
        return JSONResponse(status_code=422, content=body.model_dump())

    @app.exception_handler(Exception)
    async def on_error(_: Request, exc: Exception):
        log.exception("Unhandled error")
        body = ErrorResponseDTO(error="server_error", detail="internal server error")
        return JSONResponse(status_code=500, content=body.model_dump())


def _register_static(app: FastAPI, settings: Settings) -> None:
    web_dir = settings.static_dir / "web"
    apk = settings.static_dir / "saathi.apk"

    if apk.is_file():
        @app.get("/saathi.apk", include_in_schema=False)
        def download_apk():
            return FileResponse(apk, media_type="application/vnd.android.package-archive",
                                filename="digital-saathi.apk")

    if (web_dir / "index.html").is_file():
        app.mount("/", StaticFiles(directory=web_dir, html=True), name="web")
    else:
        @app.get("/", include_in_schema=False, response_class=HTMLResponse)
        def placeholder():
            return _PLACEHOLDER_PAGE


app = create_app()
