"""maps: place + whether the elder wants directions or just to find it."""
from __future__ import annotations

from app.schemas.enums import Intent, MapsMode, Needs
from app.domain.models import Slots, Tokens
from app.domain.slots.base import SlotExtractor


class MapsSlots(SlotExtractor):
    intents = (Intent.MAPS,)

    def extract(self, tokens: Tokens, intent: Intent) -> Slots:
        mode = MapsMode.DIRECTIONS if self.m.contains(tokens.norm, self.w.get("directions_words", [])) \
            else MapsMode.SEARCH
        query = self.strip_words(tokens, "maps_command_words")
        return Slots(query=query or None, maps_mode=mode, needs=None if query else Needs.QUERY)
