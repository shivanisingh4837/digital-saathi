"""Shape of every error response. Plain and machine-readable: the app maps
`error` (and `field`) to its own message for the user."""
from __future__ import annotations

from app.schemas.base import ResponseDTO


class ErrorResponseDTO(ResponseDTO):
    error: str                 # invalid_input | validation_error | request_too_large | too_many_requests | server_error
    detail: str                # e.g. "text is required"
    field: str | None = None   # which input caused it, when known
