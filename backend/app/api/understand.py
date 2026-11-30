"""POST /api/understand - one call per spoken command."""
from fastapi import APIRouter, Depends

from app.core.dependencies import get_understand_service
from app.schemas.understand import UnderstandRequestDTO, UnderstandResponseDTO
from app.services.understand_service import UnderstandService

router = APIRouter(tags=["understand"])


@router.post("/understand", response_model=UnderstandResponseDTO, summary="Understand one spoken command")
def understand(body: UnderstandRequestDTO,
               service: UnderstandService = Depends(get_understand_service)) -> UnderstandResponseDTO:
    return service.handle(body)
