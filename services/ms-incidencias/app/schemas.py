from pydantic import BaseModel, Field, StringConstraints
from typing import Annotated


class IncidenciaCreate(BaseModel):
    codigo_rastreo: Annotated[str, StringConstraints(strip_whitespace=True, min_length=3, max_length=40, pattern=r"^[A-Za-z0-9_-]+$")]
    id_transportista: int = Field(gt=0)
    id_tipo: int = Field(gt=0)
    descripcion: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=1000)]
