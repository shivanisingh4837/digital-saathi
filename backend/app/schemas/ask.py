"""POST /api/ask - 'kaise karte hain?': steps and/or the official video.

Flutter calls this itself, e.g. right after /api/understand says phone_setting or how_to,
while it is still asking the elder to confirm, so the answer is ready when they say "haan"."""
from __future__ import annotations

from pydantic import Field

from app.schemas.base import RequestDTO, ResponseDTO
from app.schemas.enums import AlertReason, AskKind, MoneyKind, Source


class DeviceDTO(RequestDTO):
    manufacturer: str | None = Field(None, max_length=40, examples=["samsung"],
                                     description="device_info_plus: AndroidDeviceInfo.manufacturer")
    model: str | None = Field(None, max_length=60, examples=["SM-A155F"],
                              description="device_info_plus: AndroidDeviceInfo.model")
    android_version: str | None = Field(None, max_length=10, examples=["14"],
                                        description="device_info_plus: AndroidDeviceInfo.version.release")


class AskRequestDTO(RequestDTO):
    question: str = Field(..., max_length=300, examples=["wifi kaise chalu karte hain"],
                          description="The elder's question, as heard. Must not be empty.")
    output_text_lang: str = Field(..., max_length=20, examples=["hinglish"],
                                  description="Language of title and steps: en | hi | hinglish.")
    device: DeviceDTO | None = Field(None, description="The phone, so phone-setting steps fit it. "
                                                       "Only brand, model and Android version are used.")


class LessonStepDTO(ResponseDTO):
    n: int
    text: str


class VideoDTO(ResponseDTO):
    kind: str = Field(..., description="'video' = one official video; 'channel_search' = search page on "
                                       "the app's official channel (no exact video found).")
    url: str
    video_id: str | None = None
    title: str | None = None
    channel: str = Field(..., description="Official channel handle, e.g. @WhatsApp.")


class AskResponseDTO(ResponseDTO):
    kind: AskKind
    task: str | None = Field(None, description="Lesson id (send_photo, whatsapp_block) or setting (wifi, volume).")
    action: str | None = Field(None, description="phone_setting only: on | off | up | down | open.")
    title: str | None = None
    steps: list[LessonStepDTO] = []
    open_settings: str | None = Field(None, description="phone_setting: Android Settings action to open first "
                                                        "(e.g. android.settings.panel.action.WIFI). Null = none.")
    video: VideoDTO | None = None
    money_kind: MoneyKind | None = None
    suggest_alert: bool = False
    reason: AlertReason | None = None
    cached: bool = Field(False, description="True = AI steps came from the 24 h cache.")
    source: Source = Field(..., description="fixed = reviewed Saathi steps, ai = written by Gemini for this "
                                            "phone, none = no steps (video and/or settings screen only).")
