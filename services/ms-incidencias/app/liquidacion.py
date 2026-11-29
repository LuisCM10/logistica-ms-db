"""Cliente HTTP del dominio financiero. No accede a su base de datos."""
from urllib.parse import quote
from typing import Literal
import httpx
from fastapi import HTTPException


def cambiar_retencion(base_url: str, codigo: str, accion: Literal["retener", "liberar"]) -> None:
    url = f"{base_url.rstrip('/')}/ordenes/{quote(codigo, safe='')}/{accion}"
    try:
        response = httpx.patch(url, timeout=5.0)
        response.raise_for_status()
    except httpx.HTTPStatusError as exc:
        status = exc.response.status_code
        if status in (404, 409, 422):
            raise HTTPException(409, f"Liquidación rechazó la operación {accion} (HTTP {status}).") from exc
        raise HTTPException(502, f"Respuesta inesperada de Liquidación (HTTP {status}).") from exc
    except httpx.RequestError as exc:
        raise HTTPException(503, "No fue posible confirmar la operación con ms-liquidacion.") from exc
