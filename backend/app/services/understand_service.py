"""/api/understand

Flow (each step logged):
  1. validate_input(text, language)   -> 400 if either is empty
  2. money guard (rules)              -> money_blocked
  3. contact from the app (optional)  -> locate_contact(): where the contact's words are in the text
  4. recognize_intent(text, contact)  -> sentence transformer on the FULL sentence; the contact's words
                                         are masked with a placeholder ("vyakti") so the model knows a
                                         person is addressed but the name cannot sway the intent
  5. extraction                       -> message around the known contact, or the old rule extractors
                                         (name before 'ko') when the app sent no contact

Privacy: logs never contain the elder's words, only lengths, intents and scores."""
from __future__ import annotations

import logging

from app.core.exceptions import InvalidInputError
from app.domain.intent_classifier import KeywordIntentRules
from app.domain.models import IntentResult, Slots
from app.domain.money_guard import MoneyGuard
from app.domain.slots.base import SlotExtractor
from app.schemas.enums import Intent, Needs, Source
from app.schemas.understand import UnderstandRequestDTO, UnderstandResponseDTO
from app.services.base_service import BaseService
from app.utils.embedding_model import EmbeddingModel
from app.utils.keyword_matcher import KeywordMatcher
from app.utils.tokens import Tokens
from app.utils.text_processor import TextProcessor
from app.domain.phone_settings import PhoneSettings

log = logging.getLogger(__name__)

# Intents that act on a person: only these use the contact.
CONTACT_INTENTS = {Intent.MESSAGE, Intent.CALL, Intent.VIDEO_CALL, Intent.SEND_PHOTO, Intent.SEND_VOICE}


class UnderstandService(BaseService[UnderstandRequestDTO, UnderstandResponseDTO]):
    def __init__(self, text: TextProcessor, money_guard: MoneyGuard, embedder: EmbeddingModel | None,
                 intent_examples: dict[str, list[str]], keyword_rules: KeywordIntentRules,
                 extractors: list[SlotExtractor], threshold: float, top_k: int,
                 matcher: KeywordMatcher, slot_words: dict[str, list[str]], contact_placeholder: str = "vyakti", rule_margin: float = 0.1,
                 required_words: dict[str, list[str]] | None = None,
                 phone_settings: PhoneSettings | None = None):
        self.text = text
        self.placeholder = contact_placeholder
        self.matcher = matcher
        self.words = slot_words
        self.money_guard = money_guard
        self.embedder = embedder
        self.keyword_rules = keyword_rules
        self.threshold = threshold
        self.top_k = top_k
        self.rule_margin = rule_margin
        self.phone_settings = phone_settings
        self.required = {Intent(k): v for k, v in (required_words or {}).items()}
        self.extractors: dict[Intent, SlotExtractor] = {i: ex for ex in extractors for i in ex.intents}
        self._labels, self._matrix = self._build_example_index(intent_examples)

    @property
    def intent_mode(self) -> str:
        return "embeddings" if self._matrix is not None else "keywords"

    # ---- API entry point ------------------------------------------------------
    def handle(self, request: UnderstandRequestDTO) -> UnderstandResponseDTO:
        log.info("understand: request received (chars=%d, language=%r, contact_sent=%s)",
                 len(request.text or ""), request.language, bool(request.contact and request.contact.strip()))

        text, language = self.validate_input(request.text, request.language)
        contact = self.clean_contact(request.contact)

        tokens = self.text.tokenize(text)
        log.debug("understand: tokenized into %d words", len(tokens))

        block = self.money_guard.check(tokens)
        if block is not None:
            log.info("understand: money guard blocked request (kind=%s)", block.kind.value)
            return UnderstandResponseDTO(
                intent=Intent.MONEY_BLOCKED, confidence=1.0, money_kind=block.kind, matched=block.matched,
                suggest_alert=True, reason=block.reason, source=Source.RULES)
        log.debug("understand: money guard passed")

        span = self.locate_contact(tokens, contact) if contact else None

        result = self.recognize_intent(text, contact if span else None)

        setting = self.phone_settings.detect(tokens) if self.phone_settings else None
        if setting is not None and not (span and result.intent in CONTACT_INTENTS):
            return self._phone_setting(setting, result)

        if result.intent == Intent.UNKNOWN:
            log.info("understand: intent unknown (best score=%.3f)", result.confidence)
            return UnderstandResponseDTO(intent=Intent.UNKNOWN, confidence=result.confidence,
                                         source=result.source)

        contact_source = None
        if span and result.intent in CONTACT_INTENTS:
            slots = self.extract_with_contact(tokens, span, result.intent, contact)
            contact_source = "app"
        else:
            extractor = self.extractors.get(result.intent)
            slots = extractor.extract(tokens, result.intent) if extractor else Slots()
            if slots.contact_name:
                contact_source = "text"
        log.info("understand: slots extracted (contact=%s via %s, message=%s, query=%s, needs=%s)",
                 slots.contact_name is not None, contact_source, slots.message is not None,
                 slots.query is not None, slots.needs.value if slots.needs else None)

        response = UnderstandResponseDTO(
            intent=result.intent, confidence=result.confidence,
            contact_name=slots.contact_name, contact_source=contact_source,
            message=slots.message, query=slots.query, maps_mode=slots.maps_mode, needs=slots.needs,
            source=result.source)
        log.info("understand: done (intent=%s, confidence=%.3f, source=%s)",
                 result.intent.value, result.confidence, result.source.value)
        return response

    def _phone_setting(self, setting, result: IntentResult) -> UnderstandResponseDTO:
        """Wi-Fi / volume / torch ...: the app confirms ("Wi-Fi chalu karna hai?"), opens
        `open_settings`, and calls /api/ask at the same time for the steps."""
        log.info("understand: done (intent=phone_setting, setting=%s, action=%s, model said %s)",
                 setting.setting, setting.action, result.intent.value)
        return UnderstandResponseDTO(intent=Intent.PHONE_SETTING, confidence=1.0, setting=setting.setting,
                                     action=setting.action, open_settings=setting.panel, source=Source.RULES)

    # ---- step 1: input checks -----------------------------------------------------
    def validate_input(self, text: str | None, language: str | None) -> tuple[str, str]:
        """Both values must be present and not just spaces. Returns them trimmed."""
        if text is None or not text.strip():
            log.warning("understand: validation failed - text is empty")
            raise InvalidInputError("text")
        if language is None or not language.strip():
            log.warning("understand: validation failed - language is empty")
            raise InvalidInputError("language")
        log.debug("understand: validation passed")
        return text.strip(), language.strip()

    # ---- step 3: contact sent by the app ---------------------------------------------
    @staticmethod
    def clean_contact(contact: str | None) -> str | None:
        """The contact is optional: missing, empty or blank all mean 'not sent'."""
        if contact is None or not contact.strip():
            return None
        return contact.strip()

    def locate_contact(self, tokens: Tokens, contact: str) -> tuple[int, int] | None:
        """Word span [start, end) of the contact inside the text, or None.
        Matching is on normalized words (case, script and small typos tolerated)."""
        parts = self.text.tokenize(contact).norm
        start = self.matcher.index_of(tokens.norm, " ".join(parts)) if parts else None
        if start is None:
            log.warning("understand: contact sent by the app was not found in the text, ignoring it")
            return None
        log.debug("understand: contact found at words %d-%d", start, start + len(parts))
        return start, start + len(parts)

    def mask_contact(self, tokens: Tokens, span: tuple[int, int]) -> str:
        """The full sentence with the contact's words replaced by one placeholder word.
        'Priya ko bolo ki main kal aaunga' -> 'vyakti ko bolo ki main kal aaunga'"""
        start, end = span
        masked = tokens.norm[:start] + [self.placeholder] + tokens.norm[end:]
        log.debug("understand: contact masked with placeholder (%d words)", len(masked))
        return " ".join(masked)

    def extract_with_contact(self, tokens: Tokens, span: tuple[int, int], intent: Intent, contact: str) -> Slots:
        """The app already knows WHO. For a message, cut out WHAT around the contact:
           'Priya ko bolo ki <message>'  -> words after the contact
           '<message>, Priya ko bata do' -> words before the contact (if nothing useful after)"""
        if intent != Intent.MESSAGE:
            return Slots(contact_name=contact)
        start, end = span
        message = self._message_after(tokens, end) or self._message_before(tokens, start)
        return Slots(contact_name=contact, message=message, needs=None if message else Needs.MESSAGE)

    def _message_after(self, tokens: Tokens, i: int) -> str | None:
        if i < len(tokens) and tokens.norm[i] in self.words.get("connectors", []):
            i += 1
        subordinators = set(self.words.get("message_subordinators", []))
        for j in range(i, len(tokens)):
            if tokens.norm[j] in subordinators:                 # '... bolo KI <message>'
                return self._trim_tail(tokens, j + 1, len(tokens))
        triggers = set(self.words.get("message_triggers", []))
        while i < len(tokens) and tokens.norm[i] in triggers:   # '... message bhejo <message>'
            i += 1
        return self._trim_tail(tokens, i, len(tokens))

    def _message_before(self, tokens: Tokens, end: int) -> str | None:
        triggers = set(self.words.get("message_triggers", []))
        i = 0
        while i < end and tokens.norm[i] in triggers:            # 'message bhejo <message> Priya ko'
            i += 1
        return self._trim_tail(tokens, i, end)

    def _trim_tail(self, tokens: Tokens, start: int, end: int) -> str | None:
        for phrase in sorted(self.words.get("message_tail_phrases", []), key=lambda p: -len(p.split())):
            parts = phrase.split()
            if end - len(parts) >= start and tokens.norm[end - len(parts):end] == parts:
                end -= len(parts)
                break
        return tokens.original_slice(start, end) or None

    # ---- step 4: intent ------------------------------------------------------------
    def recognize_intent(self, text: str, contact: str | None = None) -> IntentResult:
        """Sentence-transformer intent on the full sentence.

        `contact` (optional) marks which words are the person: they are masked with the
        placeholder word before embedding, matching how the example sentences are written,
        so the model reads the whole structure but only the ACTION decides the intent.
        Embed -> cosine with every example -> nearest example wins. Below the threshold, keyword
        rules get a chance before the answer becomes UNKNOWN. The "unknown" examples
        (everyday talk, not commands) let the model say "none of these" on its own."""
        tokens = self.text.tokenize(text)
        if not tokens.norm:
            log.warning("understand: nothing left after normalizing the text")
            return IntentResult(Intent.UNKNOWN, 0.0, Source.NONE)

        if contact:
            span = self.locate_contact(tokens, contact)
            if span:
                tokens = self.text.tokenize(self.mask_contact(tokens, span))

        tokens = self._mask_numbers(tokens)

        if self._matrix is None:
            log.warning("understand: embedding model not loaded, using keyword rules")
            return self._keyword_intent(tokens, best_score=0.0)

        import numpy as np  # available whenever the model is loaded

        vector = self.embedder.encode([tokens.text])[0]   # full sentence, contact masked
        scores = self._matrix @ vector
        scores = self._drop_unsupported(tokens, scores)
        # Nearest example decides. (A top-k vote that adds scores up favours intents with
        # many examples, because this model rates almost any two Hindi sentences ~0.8.)
        best = int(np.argmax(scores))
        intent, score = self._labels[best], round(float(scores[best]), 3)
        log.info("understand: embedding intent=%s score=%.3f (threshold=%.2f)", intent.value, score, self.threshold)

        if score >= self.threshold:
            near_tie = self._rule_near_tie(tokens, intent, scores)
            if near_tie is not None:
                return near_tie
            return IntentResult(intent, score, Source.EMBEDDING)
        log.info("understand: embedding score below threshold, trying keyword rules")
        return self._keyword_intent(tokens, best_score=score)

    def _mask_numbers(self, tokens):
        """Phone numbers say nothing about the intent and every one is different, so runs of
        4+ digits become the word "number" for intent detection only (the money guard and the
        slot extractors still see the real digits)."""
        if not any(w.isdigit() and len(w) >= 4 for w in tokens.norm):
            return tokens
        words = ["number" if (w.isdigit() and len(w) >= 4) else w for w in tokens.norm]
        log.debug("understand: masked digits for intent detection")
        return self.text.tokenize(" ".join(words))

    def _drop_unsupported(self, tokens, scores):
        """Intents listed in intent_required_words need one of their words in the
        sentence; without it their examples are taken out of the vote."""
        missing = [i for i, words in self.required.items() if not self.matcher.contains(tokens.norm, words)]
        if not missing:
            return scores
        scores = scores.copy()
        for idx, label in enumerate(self._labels):
            if label in missing:
                scores[idx] = -1.0
        log.debug("understand: required word missing, skipping %s", [m.value for m in missing])
        return scores

    def nearest_examples(self, text: str, contact: str | None = None, k: int | None = None) -> list[tuple[str, str, float]]:
        """Debug helper (scripts/try_intent --explain): the k closest example sentences."""
        if self._matrix is None:
            return []
        import numpy as np
        tokens = self.text.tokenize(text)
        if contact:
            span = self.locate_contact(tokens, contact)
            if span:
                tokens = self.text.tokenize(self.mask_contact(tokens, span))
        tokens = self._mask_numbers(tokens)
        scores = self._matrix @ self.embedder.encode([tokens.text])[0]
        return [(self._labels[i].value, self._sentences[i], round(float(scores[i]), 3))
                for i in np.argsort(-scores)[: k or self.top_k]]

    def _rule_near_tie(self, tokens, winner: Intent, scores) -> IntentResult | None:
        """A keyword rule settles a close call: if it points to another intent whose best
        example score is within rule_margin of the winner's, the rule's intent wins."""
        if self.rule_margin <= 0:
            return None
        rule = self.keyword_rules.classify(tokens)
        if rule is None or rule.intent == winner:
            return None
        best: dict[Intent, float] = {}
        for label, value in zip(self._labels, scores):
            if float(value) > best.get(label, -1.0):
                best[label] = float(value)
        winner_score = best.get(winner, 0.0)
        rule_score = best.get(rule.intent, -1.0)
        if rule_score >= winner_score - self.rule_margin:
            log.info("understand: keyword rule %s beats embedding %s (%.3f vs %.3f, margin=%.2f)",
                     rule.intent.value, winner.value, rule_score, winner_score, self.rule_margin)
            return IntentResult(rule.intent, round(rule_score, 3), Source.RULES)
        return None

    def _keyword_intent(self, tokens, best_score: float) -> IntentResult:
        result = self.keyword_rules.classify(tokens)
        if result is not None:
            log.info("understand: keyword intent=%s", result.intent.value)
            return result
        return IntentResult(Intent.UNKNOWN, best_score, Source.NONE)

    def _build_example_index(self, examples: dict[str, list[str]]):
        """Embed every example sentence once, at startup."""
        if self.embedder is None or not self.embedder.available:
            log.info("understand: intent mode = keywords (no embedding model)")
            return [], None
        labels: list[Intent] = []
        sentences: list[str] = []
        seen: set[str] = set()
        for name, items in examples.items():
            for sentence in items:
                norm = self.text.normalize_text(sentence.replace("{contact}", self.placeholder))
                if norm in seen:   # Devanagari and Roman copies often normalize to the same text
                    continue
                seen.add(norm)
                labels.append(Intent(name))
                sentences.append(norm)
        self._sentences = sentences
        matrix = self.embedder.encode(sentences) if sentences else None
        log.info("understand: intent mode = embeddings (%d examples, %d intents)", len(sentences), len(examples))
        return labels, matrix
