"""Every API has exactly one service class. A service takes a request DTO,
uses domain classes, and returns a response DTO. No HTTP code in here."""
from __future__ import annotations

from abc import ABC, abstractmethod
from typing import Generic, TypeVar

Req = TypeVar("Req")
Res = TypeVar("Res")


class BaseService(ABC, Generic[Req, Res]):
    @abstractmethod
    def handle(self, request: Req) -> Res: ...
