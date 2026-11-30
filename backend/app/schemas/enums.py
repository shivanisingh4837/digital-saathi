"""Closed sets of values used in API requests and responses."""
from __future__ import annotations

from enum import Enum


class Intent(str, Enum):
    MESSAGE = "message"
    CALL = "call"
    VIDEO_CALL = "video_call"
    SEND_PHOTO = "send_photo"
    SEND_VOICE = "send_voice"
    YOUTUBE = "youtube"
    SEARCH = "search"
    MAPS = "maps"
    READ_ALOUD = "read_aloud"
    SCAM_CHECK = "scam_check"
    ADD_CONTACT = "add_contact"
    HOW_TO = "how_to"
    PHONE_SETTING = "phone_setting"
    MONEY_BLOCKED = "money_blocked"
    UNKNOWN = "unknown"


class MoneyKind(str, Enum):
    SEND_MONEY = "send_money"
    OTP_SHARE = "otp_share"
    BANK_DETAILS = "bank_details"
    PAYMENT_APP = "payment_app"


class AlertReason(str, Enum):
    MONEY_REQUEST = "money_request"
    OTP_SHARE = "otp_share"
    BANK_DETAILS = "bank_details"
    PAYMENT_APP = "payment_app"
    SCAM = "scam"
    THREAT = "threat"


class Needs(str, Enum):
    CONTACT = "contact"
    MESSAGE = "message"
    QUERY = "query"
    NUMBER = "number"
    COUNTRY = "country"


class MapsMode(str, Enum):
    DIRECTIONS = "directions"
    SEARCH = "search"


class ContentCategory(str, Enum):
    NONE = "none"
    ABUSIVE = "abusive"
    SEXUAL = "sexual"
    THREAT = "threat"
    HATE = "hate"


class ScamMode(str, Enum):
    CHECK = "check"
    READ_ALOUD = "read_aloud"


class Platform(str, Enum):
    ANDROID = "android"
    WEB = "web"


class Source(str, Enum):
    RULES = "rules"
    EMBEDDING = "embedding"
    FIXED = "fixed"
    AI = "ai"
    NONE = "none"


class AskKind(str, Enum):
    SAATHI_LESSON = "saathi_lesson"     # fixed Saathi steps (+ official app video)
    PHONE_SETTING = "phone_setting"     # AI steps for this phone + Android screen to open
    APP_HOWTO = "app_howto"             # official app video only
    MONEY_BLOCKED = "money_blocked"
    UNKNOWN = "unknown"
