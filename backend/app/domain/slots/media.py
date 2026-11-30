"""youtube / search: the query is everything that is not a command word."""
from __future__ import annotations

from app.schemas.enums import Intent, Needs
from app.domain.models import Slots, Tokens
from app.domain.slots.base import SlotExtractor


class MediaSlots(SlotExtractor):
    intents = (Intent.YOUTUBE, Intent.SEARCH)

    def extract(self, tokens: Tokens, intent: Intent) -> Slots:
        query = self.strip_words(tokens, "media_command_words")
        return Slots(query=query or None, needs=None if query else Needs.QUERY)
