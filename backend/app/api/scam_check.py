"""POST /api/scam-check - is this text OK to show / read to the elder?"""
from fastapi import APIRouter, Depends

from app.core.dependencies import get_scam_check_service
from app.schemas.scam_check import ScamCheckRequestDTO, ScamCheckResponseDTO
from app.services.scam_check_service import ScamCheckService

router = APIRouter(tags=["scam-check"])


@router.post("/scam-check", response_model=ScamCheckResponseDTO,
             summary="Check whether a text is allowed (no explicit, abusive, threatening or hateful content)")
def scam_check(body: ScamCheckRequestDTO,
               service: ScamCheckService = Depends(get_scam_check_service)) -> ScamCheckResponseDTO:
    return service.handle(body)
