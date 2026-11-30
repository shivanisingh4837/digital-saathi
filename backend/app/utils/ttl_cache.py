"""Small in-memory cache where every entry expires a fixed time after it was stored.

Used by /api/ask so the same (task, phone, language) answer is not generated again for
24 hours (ASK_CACHE_TTL_HOURS). Entries expire one by one, not all at midnight, so there is
never a burst of fresh AI calls at once. Size is capped (oldest dropped first), so memory
stays bounded. Per server copy: a restart or a new Cloud Run copy starts empty, which is fine.

Only successful answers should be stored: never cache an error or a fallback."""
from __future__ import annotations

import threading
import time
from collections import OrderedDict
from typing import Callable, Generic, Hashable, TypeVar

V = TypeVar("V")


class TTLCache(Generic[V]):
    def __init__(self, ttl_seconds: float, max_entries: int = 1000,
                 clock: Callable[[], float] = time.monotonic):
        if ttl_seconds <= 0 or max_entries <= 0:
            raise ValueError("ttl_seconds and max_entries must be positive")
        self.ttl = ttl_seconds
        self.max_entries = max_entries
        self._clock = clock
        self._data: OrderedDict[Hashable, tuple[float, V]] = OrderedDict()
        self._lock = threading.Lock()   # endpoints run in a thread pool

    def get(self, key: Hashable) -> V | None:
        with self._lock:
            item = self._data.get(key)
            if item is None:
                return None
            expires_at, value = item
            if self._clock() >= expires_at:
                del self._data[key]
                return None
            return value

    def set(self, key: Hashable, value: V) -> None:
        with self._lock:
            self._data.pop(key, None)
            self._data[key] = (self._clock() + self.ttl, value)
            while len(self._data) > self.max_entries:
                self._data.popitem(last=False)      # oldest stored first

    def clear(self) -> None:
        with self._lock:
            self._data.clear()

    def __len__(self) -> int:
        with self._lock:
            now = self._clock()
            for key in [k for k, (exp, _) in self._data.items() if now >= exp]:
                del self._data[key]
            return len(self._data)
