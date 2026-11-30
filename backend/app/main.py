from pathlib import Path

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from .features.understand import UnderstandService
from .schemas import UnderstandRequest, UnderstandResponse

app = FastAPI(title="Digital Saathi API")
understand_service = UnderstandService()


@app.get("/api/health")
def health() -> dict[str, str]:
    return {"status": "ok", "model": "rules", "llm": "off"}


@app.post("/api/understand", response_model=UnderstandResponse)
def understand(request: UnderstandRequest) -> dict[str, object | None]:
    return understand_service.understand(request)


# Register the frontend last so it cannot shadow API routes.
static_dir = Path(__file__).parent / "static"
static_dir.mkdir(parents=True, exist_ok=True)
app.mount("/", StaticFiles(directory=static_dir, html=True), name="static")
