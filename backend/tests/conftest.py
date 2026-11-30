"""Shared test fixtures. Tests run in keyword mode so no model download is needed."""
import os

os.environ.setdefault("INTENT_BACKEND", "keywords")

import pytest
from fastapi.testclient import TestClient

import app.core.dependencies as dependencies
from app.main import create_app


@pytest.fixture(scope="session")
def deps():
    """The dependency providers module: deps.get_money_guard(), deps.get_understand_service(), ..."""
    dependencies.clear_cache()
    return dependencies


@pytest.fixture(scope="session")
def client(deps) -> TestClient:
    return TestClient(create_app())


@pytest.fixture
def tok(deps):
    return deps.get_text_processor().tokenize
