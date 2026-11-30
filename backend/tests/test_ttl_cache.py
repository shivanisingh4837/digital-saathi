import threading

import pytest

from app.utils.ttl_cache import TTLCache

DAY = 24 * 3600


class FakeClock:
    def __init__(self):
        self.now = 1000.0

    def __call__(self):
        return self.now


def test_hit_within_a_day():
    clock = FakeClock()
    cache = TTLCache(DAY, clock=clock)
    cache.set(("wifi_on", "samsung", "14", "hinglish"), {"steps": ["a"]})
    clock.now += DAY - 1
    assert cache.get(("wifi_on", "samsung", "14", "hinglish")) == {"steps": ["a"]}


def test_expires_after_a_day():
    clock = FakeClock()
    cache = TTLCache(DAY, clock=clock)
    cache.set("k", "v")
    clock.now += DAY
    assert cache.get("k") is None and len(cache) == 0


def test_each_entry_has_its_own_day():
    clock = FakeClock()
    cache = TTLCache(DAY, clock=clock)
    cache.set("morning", 1)
    clock.now += 12 * 3600
    cache.set("evening", 2)
    clock.now += 12 * 3600          # morning is 24 h old, evening 12 h
    assert cache.get("morning") is None and cache.get("evening") == 2


def test_storing_again_restarts_the_day():
    clock = FakeClock()
    cache = TTLCache(DAY, clock=clock)
    cache.set("k", "old")
    clock.now += DAY - 10
    cache.set("k", "new")
    clock.now += 100
    assert cache.get("k") == "new"


def test_size_cap_drops_oldest():
    cache = TTLCache(DAY, max_entries=2)
    cache.set("a", 1)
    cache.set("b", 2)
    cache.set("c", 3)
    assert cache.get("a") is None and cache.get("b") == 2 and cache.get("c") == 3


def test_clear():
    cache = TTLCache(DAY)
    cache.set("a", 1)
    cache.clear()
    assert cache.get("a") is None


def test_bad_settings_rejected():
    with pytest.raises(ValueError):
        TTLCache(0)


def test_thread_safe():
    cache = TTLCache(DAY, max_entries=50)
    def work(n):
        for i in range(500):
            cache.set((n, i % 60), i)
            cache.get((n, i % 60))
    threads = [threading.Thread(target=work, args=(n,)) for n in range(8)]
    [t.start() for t in threads]
    [t.join() for t in threads]
    assert len(cache) <= 50


def test_app_cache_is_24h_by_default(deps):
    assert deps.get_ask_cache().ttl == DAY
