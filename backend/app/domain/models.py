"""Internal data passed between domain classes (not exposed over HTTP; DTOs are)."""
from __future__ import annotations

from dataclasses import dataclass, field

from app.utils.tokens import Tokens  # noqa: F401  (re-exported)

from app.schemas.enums import AlertReason, ContentCategory, Intent, MapsMode, MoneyKind, Needs, Source


@dataclass
class IntentResult:
    intent: Intent
    confidence: float
    source: Source


@dataclass
class Slots:
    contact_name: str | None = None
    message: str | None = None
    query: str | None = None
    maps_mode: MapsMode | None = None
    needs: Needs | None = None


@dataclass
class MoneyBlock:
    kind: MoneyKind
    matched: str
    reason: AlertReason


@dataclass
class Flag:
    id: str
    matched: str
    source: str


@dataclass
class ContentResult:
    readable: bool
    category: ContentCategory = ContentCategory.NONE
    matched: str | None = None


@dataclass
class PhoneResult:
    valid: bool
    e164: str | None = None
    country: str | None = None
    readback: str | None = None
    needs: Needs | None = None
    country_guessed: bool = False


@dataclass
class Lesson:
    id: str
    title: str
    keywords: list[str]
    steps: list[str] = field(default_factory=list)
