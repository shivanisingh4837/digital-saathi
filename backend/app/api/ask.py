"""POST /api/ask - step-by-step lessons for 'kaise karte hain?'."""
from fastapi import APIRouter, Depends

from app.core.dependencies import get_ask_service
from app.schemas.ask import AskRequestDTO, AskResponseDTO
from app.services.ask_service import AskService

router = APIRouter(tags=["ask"])


@router.post("/ask", response_model=AskResponseDTO, summary="Step-by-step lesson for a 'kaise karte hain?' question")
def ask(body: AskRequestDTO, service: AskService = Depends(get_ask_service)) -> AskResponseDTO:
    return service.handle(body)
