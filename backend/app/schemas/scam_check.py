"""POST /api/scam-check - is this text OK to show / read to the elder?"""
from __future__ import annotations

from pydantic import Field

from app.schemas.base import RequestDTO, ResponseDTO


class ScamCheckRequestDTO(RequestDTO):
    text: str = Field(..., max_length=4000, description="The message to check.",
                      examples=["Papa main kal subah 9 baje aaungi"])
    output_text_lang: str = Field(..., max_length=20,
                                  description="Language of reason_text: en | hi | hinglish "
                                              "(also accepts english, hindi).",
                                  examples=["hinglish"])


class ScamCheckResponseDTO(ResponseDTO):
    text: str = Field(..., description="The same text that was sent, unchanged. Check `allowed` before "
                                       "showing or speaking it.")
    allowed: bool = Field(..., description="False = explicit, abusive, threatening or hateful text.")
    reason_text: str | None = Field(None, description="When allowed = false: why the text was not added, "
                                                      "in output_text_lang. Null when allowed.")
