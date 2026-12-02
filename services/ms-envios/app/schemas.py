from datetime import datetime
from decimal import Decimal
from typing import Optional
from pydantic import BaseModel, Field


class BodegaCreate(BaseModel):
    nombre: str = Field(..., min_length=2, max_length=100)
    ciudad: str = Field(..., min_length=2, max_length=80)
    capacidad_maxima: int = Field(..., gt=0)


class GuiaCreate(BaseModel):
    codigo_rastreo: str = Field(..., min_length=3, max_length=40)
    id_bodega_origen: int = Field(..., gt=0)
    id_bodega_destino: Optional[int] = Field(default=None, gt=0)
    id_transportista: int = Field(..., gt=0)
    peso_kg: Decimal = Field(..., gt=0)
    volumen_m3: Decimal = Field(..., gt=0)
    estado_actual: str = Field(default="EN_BODEGA")
    fecha_entrega_estimada: Optional[datetime] = None


class GuiaEstadoUpdate(BaseModel):
    estado_actual: str
    fecha_entrega_real: Optional[datetime] = None


class DespachoLoteRequest(BaseModel):
    id_transportista: int = Field(..., gt=0)