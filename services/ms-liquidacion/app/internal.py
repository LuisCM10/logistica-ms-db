import secrets
import httpx
from fastapi import Header, HTTPException
from app.config import settings

def require_internal(x_internal_token: str = Header(default="")):
    if not secrets.compare_digest(x_internal_token.encode(), settings.INTERNAL_TOKEN.encode()):
        raise HTTPException(403, "Operación interna")

def call(method, url, **kwargs):
    try:
        response = httpx.request(method, url, headers={"X-Internal-Token": settings.INTERNAL_TOKEN}, timeout=5.0, **kwargs)
        response.raise_for_status()
        return response.json()
    except httpx.HTTPStatusError as exc:
        try: detail = exc.response.json().get("detail", "Error remoto")
        except ValueError: detail = "Error remoto"
        raise HTTPException(409 if exc.response.status_code < 500 else 502, str(detail)) from exc
    except httpx.RequestError as exc:
        raise HTTPException(503, "Servicio remoto no disponible; reintente") from exc
