"""/api/ask: 'kaise karte hain?' -> what to show the elder.

Steps (one log line each; logs never contain the question):
  1. validate              question, output_text_lang (data/languages.yaml)
  2. money guard           money / OTP / bank questions -> money_blocked + alert, no lesson
  3. phone setting?        wifi, volume, ... -> AI steps for this phone (24 h cache) + screen to open
  4. lesson / app how-to   model + keywords -> fixed Saathi steps and/or official app video
  5. nothing matched       kind = unknown (the app says "family se poochiye")"""
from __future__ import annotations

import logging

from app.core.exceptions import InvalidInputError, UnsupportedValueError
from app.domain.ai_steps import AIStepWriter, Device
from app.domain.money_guard import MoneyGuard
from app.domain.phone_settings import PhoneSettings, SettingMatch
from app.domain.task_matcher import TaskMatch, TaskMatcher
from app.domain.video_finder import VideoFinder
from app.schemas.ask import AskRequestDTO, AskResponseDTO, LessonStepDTO, VideoDTO
from app.schemas.enums import AskKind, Source
from app.services.base_service import BaseService
from app.utils.text_processor import TextProcessor

log = logging.getLogger(__name__)


class AskService(BaseService[AskRequestDTO, AskResponseDTO]):
    def __init__(self, text: TextProcessor, money_guard: MoneyGuard, phone_settings: PhoneSettings,
                 tasks: TaskMatcher, steps: AIStepWriter, videos: VideoFinder, languages: dict[str, str]):
        self.text = text
        self.money_guard = money_guard
        self.phone_settings = phone_settings
        self.tasks = tasks
        self.ai_steps = steps
        self.videos = videos
        self.languages = languages

    def handle(self, request: AskRequestDTO) -> AskResponseDTO:
        question, lang = self.validate_input(request.question, request.output_text_lang)
        d = request.device
        device = Device.from_raw(d.manufacturer if d else None, d.model if d else None,
                                 d.android_version if d else None)
        log.info("ask: request received (chars=%d, lang=%s, brand=%s)", len(question), lang, device.brand)
        tokens = self.text.tokenize(question)

        block = self.money_guard.check_topic(tokens)
        if block is not None:
            log.info("ask: money question blocked (kind=%s)", block.kind.value)
            return AskResponseDTO(kind=AskKind.MONEY_BLOCKED, money_kind=block.kind, suggest_alert=True,
                                  reason=block.reason, source=Source.NONE)

        setting = self.phone_settings.detect(tokens)
        if setting is not None:
            return self._phone_setting(setting, device, lang)

        match = self.tasks.match(tokens)
        if match is not None:
            return self._lesson(match, lang)

        log.info("ask: done (kind=unknown)")
        return AskResponseDTO(kind=AskKind.UNKNOWN, source=Source.NONE)

    # ---- step 1 -------------------------------------------------------------------
    def validate_input(self, question: str | None, output_text_lang: str | None) -> tuple[str, str]:
        if question is None or not question.strip():
            log.warning("ask: rejected, question is empty")
            raise InvalidInputError("question")
        if output_text_lang is None or not output_text_lang.strip():
            log.warning("ask: rejected, output_text_lang is empty")
            raise InvalidInputError("output_text_lang")
        lang = self.languages.get(output_text_lang.strip().lower())
        if lang is None:
            log.warning("ask: rejected, unsupported output_text_lang")
            raise UnsupportedValueError("output_text_lang", sorted(self.languages))
        return question, lang

    # ---- step 3 -------------------------------------------------------------------
    def _phone_setting(self, match: SettingMatch, device: Device, lang: str) -> AskResponseDTO:
        steps, cached = self.ai_steps.steps(match, device, lang)
        log.info("ask: done (kind=phone_setting, setting=%s, action=%s, steps=%s, cached=%s)",
                 match.setting, match.action, len(steps) if steps else 0, cached)
        return AskResponseDTO(
            kind=AskKind.PHONE_SETTING, task=match.setting, action=match.action,
            title=self.phone_settings.title(match, lang), steps=_numbered(steps or []),
            open_settings=match.panel, cached=cached, source=Source.AI if steps else Source.NONE)

    # ---- step 4 -------------------------------------------------------------------
    def _lesson(self, match: TaskMatch, lang: str) -> AskResponseDTO:
        task = match.task
        video = self.videos.find(task.video)
        steps = task.steps.get(lang) or []
        kind = AskKind.SAATHI_LESSON if task.kind == "saathi" else AskKind.APP_HOWTO
        log.info("ask: done (kind=%s, task=%s via %s, video=%s)", kind.value, task.id, match.source,
                 video["kind"] if video else None)
        return AskResponseDTO(
            kind=kind, task=task.id, title=task.title.get(lang) or task.title.get("en"),
            steps=_numbered(steps), video=VideoDTO(**video) if video else None,
            source=Source.FIXED if steps else Source.NONE)


def _numbered(steps: list[str]) -> list[LessonStepDTO]:
    return [LessonStepDTO(n=i, text=s) for i, s in enumerate(steps, start=1)]
