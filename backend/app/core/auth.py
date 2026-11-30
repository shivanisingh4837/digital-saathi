"""API key check: the Digital Saathi app sends `X-API-Key: <key>` with every /api/* request.

Keys come from the API_KEYS environment variable (comma-separated) and live only on the
server. With no keys configured the check is off, for local development and tests.

A key built into an APK can be extracted by a determined person, so this stops scanners,
bots and casual use; the rate limit (core/security.py) and the Cloud Run instance cap limit
what a leaked key can cost. Rotate a leaked key: deploy with "new,old", ship the new APK,
then deploy with "new" only."""
from __future__ import annotations

import hmac
import logging

from fastapi import Request, Security
from fastapi.security import APIKeyHeader

from app.core.exceptions import UnauthorizedError

log = logging.getLogger(__name__)

API_KEY_HEADER = "X-API-Key"
_header = APIKeyHeader(name=API_KEY_HEADER, auto_error=False,
                       description="Key the Digital Saathi app sends with every request.")


def require_api_key(request: Request, key: str | None = Security(_header)) -> None:
    """Constant-time compare against each configured key. The key is never logged."""
    keys = request.app.state.settings.api_keys
    if not keys:
        return
    if key and any(hmac.compare_digest(key.encode(), k.encode()) for k in keys):
        return
    log.warning("auth: rejected %s (%s)", request.url.path, "no key" if not key else "wrong key")
    raise UnauthorizedError()
