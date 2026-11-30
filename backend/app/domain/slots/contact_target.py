"""call / video_call / send_photo / send_voice: only WHO is needed."""
from __future__ import annotations

from app.schemas.enums import Intent, Needs
from app.domain.models import Slots, Tokens
from app.domain.slots.base import SlotExtractor


class ContactTargetSlots(SlotExtractor):
    intents = (Intent.CALL, Intent.VIDEO_CALL, Intent.SEND_PHOTO, Intent.SEND_VOICE)

    def extract(self, tokens: Tokens, intent: Intent) -> Slots:
        ko = self.find_connector(tokens)
        end = ko if ko is not None else len(tokens)
        name = self.contact_name(tokens, end)
        return Slots(contact_name=name, needs=None if name else Needs.CONTACT)
