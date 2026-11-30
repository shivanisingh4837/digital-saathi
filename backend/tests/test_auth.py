"""X-API-Key on every /api/* route except /api/health."""
import logging

import pytest
from fastapi.testclient import TestClient

from app.core.config import Settings
from app.main import create_app

KEY, OLD_KEY = "test-key-123", "old-key-456"
BODY = {"text": "Priya ko call karo", "language": "hinglish"}
PROTECTED = [
    ("/api/understand", BODY),
    ("/api/scam-check", {"text": "hello", "output_text_lang": "en"}),
    ("/api/contact/parse", {"text": "Priya ka number 9876543210"}),
    ("/api/ask", {"question": "photo kaise bhejte hain", "output_text_lang": "en"}),
]


@pytest.fixture(scope="module")
def secured(deps):
    return TestClient(create_app(Settings(api_keys=(KEY, OLD_KEY))))


@pytest.mark.parametrize("path,body", PROTECTED)
def test_no_key_is_401(secured, path, body):
    r = secured.post(path, json=body)
    assert r.status_code == 401
    assert r.json() == {"error": "unauthorized", "detail": "missing or invalid API key", "field": None}


@pytest.mark.parametrize("path,body", PROTECTED)
def test_wrong_key_is_401(secured, path, body):
    assert secured.post(path, json=body, headers={"X-API-Key": "nope"}).status_code == 401


@pytest.mark.parametrize("path,body", PROTECTED)
def test_right_key_works(secured, path, body):
    assert secured.post(path, json=body, headers={"X-API-Key": KEY}).status_code == 200


def test_second_key_works_for_rotation(secured):
    assert secured.post("/api/understand", json=BODY, headers={"X-API-Key": OLD_KEY}).status_code == 200


def test_health_stays_open(secured):
    assert secured.get("/api/health").status_code == 200


def test_key_checked_before_input(secured):
    """No key + bad body -> 401, not a validation error that reveals the API shape."""
    assert secured.post("/api/understand", json={}).status_code == 401


def test_no_keys_configured_means_open(client):
    assert client.post("/api/understand", json=BODY).status_code == 200


def test_key_never_logged_or_printed(secured, caplog):
    with caplog.at_level(logging.DEBUG):
        secured.post("/api/understand", json=BODY, headers={"X-API-Key": "wrong-secret-value"})
        secured.post("/api/understand", json=BODY, headers={"X-API-Key": KEY})
    assert "wrong-secret-value" not in caplog.text and KEY not in caplog.text
    assert KEY not in repr(Settings(api_keys=(KEY,)))
