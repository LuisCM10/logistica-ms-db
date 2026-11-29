from typing import Literal
from pydantic import BaseModel


class TestPermisoRequest(BaseModel):
    """Peticion para simular una operacion SQL controlada bajo el rol activo."""

    db: Literal["incidencias", "envios", "liquidacion"] = "incidencias"
    operacion: Literal[
        "delete_auditoria",
        "insert_incidencia",
        "delete_historial",
        "insert_bodega",
        "insert_transportista",
        "delete_liquidacion",
        "select_vista",
    ] = "delete_auditoria"
