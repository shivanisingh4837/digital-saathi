"""Official how-to video for a lesson, from the app's OWN YouTube channel only.

Order: video_id checked by a person (lessons.yaml) -> live search on that channel (cached 24 h)
-> a search link on that channel (always works, no API, no quota)."""
from __future__ import annotations

import logging
import urllib.parse

from app.utils.ttl_cache import TTLCache
from app.utils.youtube_client import YouTubeClient

log = logging.getLogger(__name__)


class VideoFinder:
    def __init__(self, youtube: YouTubeClient, cache: TTLCache):
        self.youtube = youtube
        self.cache = cache

    def find(self, spec: dict | None) -> dict | None:
        if not spec or not spec.get("channel") or not spec.get("query"):
            return None
        channel, query = spec["channel"], spec["query"]
        if spec.get("video_id"):
            return self._video(spec["video_id"], spec.get("title"), channel)

        key = ("video", channel, query)
        cached = self.cache.get(key)
        if cached is not None:
            return cached
        if self.youtube.ready:
            found = self.youtube.search_channel(channel, query)
            if found:
                video = self._video(found[0]["video_id"], found[0]["title"], channel)
                self.cache.set(key, video)
                log.info("ask: video found on %s", channel)
                return video
        log.info("ask: no video id, giving channel search link (%s)", channel)
        return {"kind": "channel_search", "video_id": None, "title": None, "channel": channel,
                "url": f"https://www.youtube.com/{channel}/search?query={urllib.parse.quote(query)}"}

    @staticmethod
    def _video(video_id: str, title: str | None, channel: str) -> dict:
        return {"kind": "video", "video_id": video_id, "title": title, "channel": channel,
                "url": f"https://www.youtube.com/watch?v={video_id}"}
