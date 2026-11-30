"""message: '<name> ko bolo ki <message>' -> contact_name + exact message words."""
from __future__ import annotations

from app.schemas.enums import Intent, Needs
from app.domain.models import Slots, Tokens
from app.domain.slots.base import SlotExtractor


class MessageSlots(SlotExtractor):
    intents = (Intent.MESSAGE,)

    def extract(self, tokens: Tokens, intent: Intent) -> Slots:
        ko = self.find_connector(tokens)
        name = self.contact_name(tokens, ko) if ko is not None else None
        message = self._message(tokens, (ko + 1) if ko is not None else 0)

        needs = None
        if not name:
            needs = Needs.CONTACT
        elif not message:
            needs = Needs.MESSAGE
        return Slots(contact_name=name, message=message, needs=needs)

    def _message(self, tokens: Tokens, start: int) -> str | None:
        subordinators = set(self.w.get("message_subordinators", []))   # ki, ke
        triggers = set(self.w.get("message_triggers", []))             # bolo, likho, message ...

        # Preferred: everything after the first 'ki' / 'ke'.
        for i in range(start, len(tokens)):
            if tokens.norm[i] in subordinators:
                return self._trim_tail(tokens, i + 1) or None

        # Otherwise: skip leading trigger words after 'ko'.
        i = start
        while i < len(tokens) and tokens.norm[i] in triggers:
            i += 1
        return self._trim_tail(tokens, i) or None

    def _trim_tail(self, tokens: Tokens, start: int) -> str:
        """Drop a trailing command phrase ('... bhej do', '... bata dena')."""
        end = len(tokens)
        for phrase in sorted(self.w.get("message_tail_phrases", []), key=lambda p: -len(p.split())):
            parts = phrase.split()
            n = len(parts)
            if end - n >= start and tokens.norm[end - n:end] == parts:
                end -= n
                break
        return tokens.original_slice(start, end)
