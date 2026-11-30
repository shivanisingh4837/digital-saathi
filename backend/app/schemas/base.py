"""Base classes for all DTOs (data transfer objects).

RequestDTO  - what an API accepts: unknown fields are rejected, text is trimmed.
ResponseDTO - what an API returns: always the same shape, unused fields are null."""
from __future__ import annotations

from pydantic import BaseModel, ConfigDict


class RequestDTO(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class ResponseDTO(BaseModel):
    model_config = ConfigDict(use_enum_values=True, validate_default=True)
