from typing import Literal

from pydantic import BaseModel, Field


class MatchedContact(BaseModel):
    """Contact context matched by Flutter; phone numbers stay on the device."""

    id: str = Field(min_length=1, max_length=80)
    name: str = Field(min_length=1, max_length=80)
    relation: str | None = Field(default=None, max_length=40)


class UnderstandRequest(BaseModel):
    text: str = Field(min_length=1, max_length=500)
    language: Literal["hinglish", "hindi"] = "hinglish"
    platform: Literal["android", "web"] = "web"
    matched_contact: MatchedContact | None = None


class UnderstandResponse(BaseModel):
    intent: Literal[
        "send_message", "call", "how_to", "money_blocked", "unknown"
    ]
    contact_name: str | None = None
    message: str | None = None
    needs: Literal["contact", "message"] | None = None
    lesson: Literal["send_message", "call"] | None = None
    setting: str | None = None
    setting_action: str | None = None
    money_kind: str | None = None
    matched: str | None = None
    suggest_alert: bool = False
    reason: str | None = None
    say_hi: str | None = None
    confidence: float = 1.0
    source: Literal["rules"] = "rules"

