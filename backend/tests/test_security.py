"""core/security.py: headers, body size limit, rate limit."""
from dataclasses import replace

from fastapi.testclient import TestClient

from app.core.config import Settings
from app.main import create_app


def test_security_headers(client):
    r = client.get("/api/health")
    assert r.headers["X-Content-Type-Options"] == "nosniff"
    assert r.headers["X-Frame-Options"] == "DENY"


def test_body_too_large(client):
    big = "a" * 20_000
    r = client.post("/api/understand", content=f'{{"text": "{big}"}}',
                    headers={"content-type": "application/json"})
    assert r.status_code == 413 and r.json()["error"] == "request_too_large"


def test_rate_limit():
    app = create_app(replace(Settings(), rate_limit_per_minute=3))
    c = TestClient(app)
    codes = [c.get("/api/health").status_code for _ in range(4)]
    assert codes == [200, 200, 200, 429]
