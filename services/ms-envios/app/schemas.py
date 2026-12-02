from datetime import datetime
from decimal import Decimal
from typing import Optional, Literal
from pydantic import BaseModel, Field


class BodegaCreate(BaseModel):
    nombre: str = Field(..., min_length=2, max_length=100)
    ciudad: str = Field(..., min_length=2, max_length=80)
    capacidad_maxima: int = Field(..., gt=0)


class GuiaCreate(BaseModel):
    codigo_rastreo: str = Field(..., min_length=3, max_length=40, pattern=r"^[A-Za-z0-9_-]+$")
    id_bodega_origen: int = Field(..., gt=0)
    id_bodega_destino: int = Field(gt=0)
    id_transportista: int = Field(..., gt=0)
    peso_kg: Decimal = Field(..., gt=0)
    volumen_m3: Decimal = Field(..., gt=0)
    estado_actual: Literal["CREADA", "EN_BODEGA"] = "EN_BODEGA"
    fecha_entrega_estimada: datetime
    express: bool = False


class GuiaEstadoUpdate(BaseModel):
    estado_actual: Literal["CREADA", "EN_BODEGA", "EN_RUTA", "ENTREGADO", "DEVUELTO"]
    id_bodega_destino: Optional[int] = Field(default=None, gt=0)
    fecha_entrega_real: Optional[datetime] = None


class DespachoLoteRequest(BaseModel):
    id_transportista: int = Field(..., gt=0)