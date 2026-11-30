"""/api/contact/parse: spoken name + number -> validated international number.

Steps (one log line each; logs never contain the digits or the name):
  1. validate input            -> 400 "text is required"
  2. spoken digits -> digits   ("nau aath ...", "double", "plus", written digits)
  3. validate the number       (libphonenumber: country code > country_hint > Indian mobile >
                                guessed country (country_guessed=true) > needs=number)
  4. find the name             ("<name> ka number", "<name> naam se"); none -> needs=contact
Returns data and `needs`; the app decides what to ask or read back."""
from __future__ import annotations

import logging

from app.core.exceptions import InvalidInputError
from app.domain.phone_validator import PhoneValidator
from app.schemas.contact import ContactParseRequestDTO, ContactParseResponseDTO
from app.schemas.enums import Needs
from app.services.base_service import BaseService
from app.utils.spoken_numbers import SpokenNumberParser
from app.utils.text_processor import TextProcessor

log = logging.getLogger(__name__)


class ContactService(BaseService[ContactParseRequestDTO, ContactParseResponseDTO]):
    def __init__(self, text: TextProcessor, numbers: SpokenNumberParser, validator: PhoneValidator,
                 name_stop_words: list[str], connectors: list[str] | None = None,
                 markers: list[str] | None = None, max_name_words: int = 4):
        self.text = text
        self.numbers = numbers
        self.validator = validator
        self.stop = set(name_stop_words)
        self.connectors = set(connectors or ["ka", "ki", "ke"])
        self.markers = set(markers or ["number", "contact"])
        self.max_name_words = max_name_words

    def handle(self, request: ContactParseRequestDTO) -> ContactParseResponseDTO:
        text = self.validate_input(request.text)
        country_hint = (request.country_hint or "").strip() or None
        log.info("contact: request received (chars=%d, country_hint=%s)", len(text), country_hint is not None)

        tokens = self.text.tokenize(text)
        digits, _ = self.numbers.parse(tokens.norm)
        name = self.find_name(tokens)
        log.info("contact: parsed (digits=%d, name_found=%s)", len(digits.lstrip("+")), name is not None)

        if not digits:
            log.info("contact: done (valid=False, needs=number)")
            return ContactParseResponseDTO(valid=False, name=name, needs=Needs.NUMBER)

        hint = self.text.normalize_text(country_hint) if country_hint else None
        result = self.validator.validate(digits, hint)
        if not result.valid:
            log.info("contact: done (valid=False, needs=%s)", result.needs.value)
            return ContactParseResponseDTO(valid=False, name=name, needs=result.needs)

        needs = None if name else Needs.CONTACT
        log.info("contact: done (valid=True, country=%s, guessed=%s, needs=%s)", result.country,
                 result.country_guessed, needs.value if needs else None)
        return ContactParseResponseDTO(valid=True, name=name, phone_e164=result.e164, country=result.country,
                                       readback=result.readback, needs=needs,
                                       country_guessed=result.country_guessed)

    # ---- step 1 -------------------------------------------------------------------
    def validate_input(self, text: str | None) -> str:
        if text is None or not text.strip():
            log.warning("contact: rejected, text is empty")
            raise InvalidInputError("text")
        return text

    # ---- step 4 -------------------------------------------------------------------
    def find_name(self, tokens) -> str | None:
        """Words right before "ka number" / "ka contact" or before "naam se". No pattern -> None,
        so the app asks for the name instead of saving a wrong one."""
        norm = tokens.norm
        for i, word in enumerate(norm):
            nxt = norm[i + 1] if i + 1 < len(norm) else None
            if (word in self.connectors and nxt in self.markers) or (word == "naam" and nxt == "se"):
                name = self._words_before(tokens, i)
                if name:
                    return name
        return None

    def _words_before(self, tokens, end: int) -> str | None:
        kept: list[str] = []
        i = end - 1
        while i >= 0 and len(kept) < self.max_name_words:
            word = tokens.norm[i]
            if word in self.stop or any(ch.isdigit() for ch in word):
                break
            kept.insert(0, tokens.original[i])
            i -= 1
        return " ".join(kept).title() if kept else None
