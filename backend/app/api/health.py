"""GET /api/health"""
from fastapi import APIRouter, Depends

from app.core.dependencies import get_health_service
from app.schemas.health import HealthResponseDTO
from app.services.health_service import HealthService

router = APIRouter(tags=["health"])


@router.get("/health", response_model=HealthResponseDTO, summary="Service status")
def health(service: HealthService = Depends(get_health_service)) -> HealthResponseDTO:
    return service.handle()
