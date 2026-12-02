from datetime import date
from typing import Literal
from pydantic import BaseModel, Field


class TarifaCreate(BaseModel):
    origen_ciudad: str = Field(min_length=2, max_length=80)
    destino_ciudad: str = Field(min_length=2, max_length=80)
    tarifa_base: float = Field(ge=0)
    costo_por_kg: float = Field(gt=0)
    recargo_express: float = Field(default=0.0, ge=0)


class OrdenCreate(BaseModel):
    codigo_rastreo: str = Field(min_length=2, max_length=40)
    id_transportista: int = Field(gt=0)
    valor_flete: float | None = Field(default=None, gt=0)
    origen_ciudad: str | None = Field(default=None, max_length=80)
    destino_ciudad: str | None = Field(default=None, max_length=80)
    peso_kg: float | None = Field(default=None, gt=0)
    volumen_m3: float | None = Field(default=None, ge=0)
    monto_multa: float = Field(default=0.0, ge=0)
    monto_bono: float = Field(default=0.0, ge=0)
    express: bool = False


class GenerarLiquidacionRequest(BaseModel):
    id_transportista: int = Field(gt=0)
    fecha_corte: date | None = None


class LiquidacionEstadoUpdate(BaseModel):
    estado: Literal["BORRADOR", "APROBADA", "PAGADA"]


class TransportistaCreate(BaseModel):
    nombre: str = Field(min_length=2,max_length=120)
    documento: str = Field(min_length=2,max_length=30)
