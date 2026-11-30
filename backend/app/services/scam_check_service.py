"""/api/scam-check: is a message OK to show or read aloud to the elder?

Checks the text against the content rules (keywords/content.yaml: threat, sexual, hate,
abusive). The text always comes back unchanged; `allowed` says whether the app may show or
speak it. When it is not allowed, `reason_text` says why, in the requested output_text_lang
(wording in data/blocked_text_messages.yaml).
Logs never include the message itself, only its length and the category that matched."""
from __future__ import annotations

import logging

from app.core.exceptions import InvalidInputError, UnsupportedValueError
from app.domain.content_checker import ContentChecker
from app.schemas.enums import ContentCategory
from app.schemas.scam_check import ScamCheckRequestDTO, ScamCheckResponseDTO
from app.services.base_service import BaseService
from app.utils.text_processor import TextProcessor

log = logging.getLogger(__name__)


class ScamCheckService(BaseService[ScamCheckRequestDTO, ScamCheckResponseDTO]):
    def __init__(self, text: TextProcessor, content: ContentChecker, blocked_messages: dict):
        self.text = text
        self.content = content
        self.languages: dict[str, str] = blocked_messages["languages"]
        self.messages: dict[str, dict[str, str]] = blocked_messages["messages"]

    def handle(self, request: ScamCheckRequestDTO) -> ScamCheckResponseDTO:
        text, lang = self.validate_input(request.text, request.output_text_lang)
        log.info("scam-check: request received (chars=%d, output_text_lang=%s)", len(text), lang)

        category = self.check_content(text)
        allowed = category == ContentCategory.NONE
        reason = None if allowed else self.reason_text(category, lang)
        log.info("scam-check: done (allowed=%s)", allowed)
        return ScamCheckResponseDTO(text=text, allowed=allowed, reason_text=reason)

    def validate_input(self, text: str | None, output_text_lang: str | None) -> tuple[str, str]:
        if text is None or not text.strip():
            log.warning("scam-check: rejected, text is empty")
            raise InvalidInputError("text")
        if output_text_lang is None or not output_text_lang.strip():
            log.warning("scam-check: rejected, output_text_lang is empty")
            raise InvalidInputError("output_text_lang")
        lang = self.languages.get(output_text_lang.strip().lower())
        if lang is None:
            log.warning("scam-check: rejected, unsupported output_text_lang=%r", output_text_lang)
            raise UnsupportedValueError("output_text_lang", sorted(self.languages))
        return text, lang

    def check_content(self, text: str) -> ContentCategory:
        result = self.content.check(self.text.tokenize(text))
        if not result.readable:
            log.info("scam-check: not allowed (category=%s)", result.category.value)
        return result.category if not result.readable else ContentCategory.NONE

    def reason_text(self, category: ContentCategory, lang: str) -> str:
        return self.messages[lang][category.value]
