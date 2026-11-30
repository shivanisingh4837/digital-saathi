"""YouTube Data API v3 client (API key), standard library only.

Only two calls are used:
  channels.list?forHandle=@WhatsApp  -> the official channel's id   (1 unit; cached for good)
  search.list?channelId=...&q=...    -> best matching video ON THAT CHANNEL ONLY
search.list is rationed (default ~100 calls a day), so /api/ask caches results for 24 h and
scripts/resolve_videos.py stores checked video ids in lessons.yaml ahead of time.
Every failure returns None; the caller then gives a channel search link (no API needed)."""
from __future__ import annotations

import json
import logging
import threading
import urllib.error
import urllib.parse
import urllib.request

log = logging.getLogger(__name__)

_API = "https://www.googleapis.com/youtube/v3/"


class YouTubeClient:
    def __init__(self, api_key: str, timeout_s: float = 5.0):
        self.api_key = api_key
        self.timeout_s = timeout_s
        self._channel_ids: dict[str, str] = {}
        self._lock = threading.Lock()

    @property
    def ready(self) -> bool:
        return bool(self.api_key)

    def channel(self, handle: str) -> dict | None:
        """{'id', 'title', 'handle'} for an @handle, or None."""
        data = self._get("channels", {"part": "snippet", "forHandle": handle})
        items = (data or {}).get("items") or []
        if not items:
            return None
        return {"id": items[0]["id"], "title": items[0]["snippet"]["title"],
                "handle": items[0]["snippet"].get("customUrl", handle)}

    def channel_id(self, handle: str) -> str | None:
        with self._lock:
            if handle in self._channel_ids:
                return self._channel_ids[handle]
        found = self.channel(handle)
        if found:
            with self._lock:
                self._channel_ids[handle] = found["id"]
            return found["id"]
        return None

    def search_channel(self, handle: str, query: str, max_results: int = 1) -> list[dict]:
        """Videos from that channel only: [{'video_id', 'title'}]."""
        channel_id = self.channel_id(handle)
        if not channel_id:
            return []
        data = self._get("search", {"part": "snippet", "channelId": channel_id, "q": query,
                                    "type": "video", "maxResults": max_results,
                                    "regionCode": "IN", "safeSearch": "strict"})
        out = []
        for item in (data or {}).get("items") or []:
            vid = (item.get("id") or {}).get("videoId")
            if vid:
                out.append({"video_id": vid, "title": item["snippet"]["title"]})
        return out

    def _get(self, method: str, params: dict) -> dict | None:
        if not self.ready:
            return None
        url = _API + method + "?" + urllib.parse.urlencode(params)
        req = urllib.request.Request(url, headers={"X-Goog-Api-Key": self.api_key})
        try:
            with urllib.request.urlopen(req, timeout=self.timeout_s) as resp:
                return json.loads(resp.read())
        except urllib.error.HTTPError as err:
            log.warning("youtube: %s HTTP %s", method, err.code)
        except Exception as exc:
            log.warning("youtube: %s failed (%s)", method, type(exc).__name__)
        return None
