"""POST /api/contact/parse - spoken name + number -> validated phone number."""
from fastapi import APIRouter, Depends

from app.core.dependencies import get_contact_service
from app.schemas.contact import ContactParseRequestDTO, ContactParseResponseDTO
from app.services.contact_service import ContactService

router = APIRouter(tags=["contact"])


@router.post("/contact/parse", response_model=ContactParseResponseDTO,
             summary="Turn a spoken name + number into a validated phone number")
def parse_contact(body: ContactParseRequestDTO,
                  service: ContactService = Depends(get_contact_service)) -> ContactParseResponseDTO:
    return service.handle(body)
