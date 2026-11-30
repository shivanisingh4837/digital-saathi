"""POST /api/contact/parse - spoken name + number -> validated phone number."""
from __future__ import annotations

from pydantic import Field

from app.schemas.enums import Needs
from app.schemas.base import RequestDTO, ResponseDTO


class ContactParseRequestDTO(RequestDTO):
    text: str = Field(..., max_length=300,
                      examples=["Sharma ji ka number jodo nau aath saat chhe paanch chaar teen do ek shunya"])
    country_hint: str | None = Field(None, max_length=40,
                                     description="Second call only: the country the elder named, e.g. 'america'.")


class ContactParseResponseDTO(ResponseDTO):
    valid: bool
    name: str | None = None
    phone_e164: str | None = Field(None, description="International format, e.g. +919876543210.")
    country: str | None = Field(None, description="ISO region, e.g. IN, US.")
    readback: str | None = Field(None, description="Number grouped for reading back, e.g. '98765, 43210'.")
    needs: Needs | None = None
    country_guessed: bool = Field(False, description="True = no country was given and the number is not "
                                                     "an Indian mobile, so the country was guessed. "
                                                     "Read it back before saving.")
