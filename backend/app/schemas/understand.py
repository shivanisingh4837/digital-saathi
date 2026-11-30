"""POST /api/understand - one call per spoken command."""
from __future__ import annotations

from pydantic import Field

from app.schemas.enums import AlertReason, Intent, MapsMode, MoneyKind, Needs, Source
from app.schemas.base import RequestDTO, ResponseDTO


class UnderstandRequestDTO(RequestDTO):
    text: str = Field(..., max_length=500,
                      description="Final speech-to-text result, exactly as heard. Must not be empty.",
                      examples=["Priya ko bolo ki main kal subah aaunga"])
    language: str = Field(..., max_length=20,
                          description="Language of the text as set in the app (e.g. 'hinglish', 'hi'). "
                                      "Must not be empty. Not used for processing yet.",
                          examples=["hinglish"])
    contact: str | None = Field(None, max_length=60,
                                description="Optional. Sent only when the app found a saved contact in the text: "
                                            "the matching words exactly as they appear in `text` (e.g. 'Priya', "
                                            "'beti', 'Sharma ji'). Leave out when no contact was recognised.",
                                examples=["Priya"])


class UnderstandResponseDTO(ResponseDTO):
    intent: Intent
    confidence: float = Field(..., ge=0, le=1)
    contact_name: str | None = Field(None, description="The contact for this action: the app's `contact` when it "
                                                          "sent one, otherwise the name found in the text (Roman script).")
    contact_source: str | None = Field(None, description="'app' = the contact the app sent, 'text' = found by the "
                                                          "backend, null = no contact for this intent.")
    message: str | None = Field(None, description="Exact words to send, never changed.")
    query: str | None = Field(None, description="Search words for youtube / search / maps.")
    maps_mode: MapsMode | None = None
    money_kind: MoneyKind | None = None
    matched: str | None = Field(None, description="Words that triggered a money block.")
    needs: Needs | None = Field(None, description="Missing part; the app asks the elder for it.")
    setting: str | None = Field(None, description="phone_setting: wifi | bluetooth | mobile_data | volume | "
                                                  "brightness | torch | font_size.")
    action: str | None = Field(None, description="phone_setting: on | off | up | down | open.")
    open_settings: str | None = Field(None, description="phone_setting: Android Settings action to open "
                                                        "(e.g. android.settings.panel.action.WIFI); null = none.")
    suggest_alert: bool = False
    reason: AlertReason | None = None
    source: Source
