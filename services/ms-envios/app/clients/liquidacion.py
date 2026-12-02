from datetime import datetime
from decimal import Decimal
import httpx
from pydantic import BaseModel


class LiquidacionClientError(Exception):
    """Error al notificar una entrega a ms-liquidacion."""


class LiquidacionEntregaPayload(BaseModel):
    id_guia: int
    codigo_rastreo: str
    id_bodega_origen: int
    id_bodega_destino: int
    id_transportista: int
    peso_kg: Decimal | float
    volumen_m3: Decimal | float
    estado_actual: str
    fecha_entrega_real: datetime | str


def notificar_entrega_liquidacion(
    base_url: str,
    payload: LiquidacionEntregaPayload,
    timeout: float = 5.0,
) -> dict:
    url = f"{base_url.rstrip('/')}/liquidaciones/desde-entrega"
    try:
        with httpx.Client(timeout=timeout) as client:
            response = client.post(url, json=payload.model_dump(mode="json"))
            response.raise_for_status()
            return response.json() if response.content else {}
    except httpx.HTTPError as exc:
        raise LiquidacionClientError(str(exc)) from exc