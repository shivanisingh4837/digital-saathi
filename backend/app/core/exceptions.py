"""Application errors. They carry a machine-readable code and a plain message;
the Flutter app decides what to show or say to the user."""
from __future__ import annotations


class AppError(Exception):
    status_code: int = 400
    error: str = "app_error"

    def __init__(self, detail: str, field: str | None = None):
        super().__init__(detail)
        self.detail = detail
        self.field = field


class InvalidInputError(AppError):
    """A required input is missing or empty (HTTP 400)."""
    status_code = 400
    error = "invalid_input"

    def __init__(self, field: str):
        super().__init__(f"{field} is required", field=field)


class UnauthorizedError(AppError):
    """Missing or wrong API key (HTTP 401)."""
    status_code = 401
    error = "unauthorized"

    def __init__(self):
        super().__init__("missing or invalid API key")


class UnsupportedValueError(AppError):
    """A value is present but not one of the supported options (HTTP 400)."""
    status_code = 400
    error = "unsupported_value"

    def __init__(self, field: str, supported: list[str]):
        super().__init__(f"{field} must be one of: {', '.join(supported)}", field=field)
