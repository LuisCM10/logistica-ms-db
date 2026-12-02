import logging
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.clients.liquidacion import (
    LiquidacionClientError,
    LiquidacionEntregaPayload,
    notificar_entrega_liquidacion,
)
from app.config import settings
from app.db import get_db
from app.schemas import GuiaCreate, GuiaEstadoUpdate

router = APIRouter(prefix="/guias", tags=["Guias"])
logger = logging.getLogger(__name__)


@router.get("")
def listar_guias(db: Session = Depends(get_db)):
    rows = db.execute(
        text("SELECT * FROM guias ORDER BY id_guia DESC")
    ).mappings().all()
    return [dict(r) for r in rows]


@router.post("", status_code=201)
def crear_guia(payload: GuiaCreate, db: Session = Depends(get_db)):
    try:
        row = db.execute(
            text("""
                INSERT INTO guias (
                    codigo_rastreo, id_bodega_origen, id_bodega_destino,
                    id_transportista, peso_kg, volumen_m3, estado_actual,
                    fecha_entrega_estimada
                )
                VALUES (
                    :codigo_rastreo, :id_bodega_origen, :id_bodega_destino,
                    :id_transportista, :peso_kg, :volumen_m3, :estado_actual,
                    :fecha_entrega_estimada
                )
                RETURNING *
            """),
            payload.model_dump(),
        ).mappings().first()

        db.execute(
            text("""
                INSERT INTO historial_estados (id_guia, estado_anterior, estado_nuevo, observacion)
                VALUES (:id_guia, NULL, :estado_nuevo, 'Creacion inicial de guia')
            """),
            {"id_guia": row["id_guia"], "estado_nuevo": row["estado_actual"]},
        )
        db.commit()
        return dict(row)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(status_code=400, detail=str(exc.orig))


@router.patch("/{id_guia}/estado")
def actualizar_estado_guia(id_guia: int, payload: GuiaEstadoUpdate, db: Session = Depends(get_db)):
    try:
        actual = db.execute(
            text("SELECT * FROM guias WHERE id_guia = :id_guia"),
            {"id_guia": id_guia},
        ).mappings().first()

        if not actual:
            raise HTTPException(status_code=404, detail="Guia no encontrada")

        estado_anterior = actual["estado_actual"]
        nuevo_estado = payload.estado_actual
        fecha_real_efectiva = payload.fecha_entrega_real or actual["fecha_entrega_real"]

        if nuevo_estado == "ENTREGADO" and fecha_real_efectiva is None:
            fecha_real_efectiva = datetime.now(timezone.utc)

        row = db.execute(
            text("""
                UPDATE guias
                SET estado_actual = :estado_actual,
                    fecha_entrega_real = :fecha_entrega_real
                WHERE id_guia = :id_guia
                RETURNING *
            """),
            {
                "id_guia": id_guia,
                "estado_actual": nuevo_estado,
                "fecha_entrega_real": fecha_real_efectiva,
            },
        ).mappings().first()

        db.commit()
        guia_dict = dict(row)

        transicion_a_entregado = (
            estado_anterior != "ENTREGADO" and guia_dict["estado_actual"] == "ENTREGADO"
        )

        if transicion_a_entregado:
            if guia_dict["id_bodega_destino"] is None:
                logger.warning(
                    "Guia id_guia=%s (%s) marcada ENTREGADO sin id_bodega_destino; se omite notificacion a ms-liquidacion",
                    guia_dict["id_guia"],
                    guia_dict["codigo_rastreo"],
                )
            else:
                liquidacion_payload = LiquidacionEntregaPayload(
                    id_guia=guia_dict["id_guia"],
                    codigo_rastreo=guia_dict["codigo_rastreo"],
                    id_bodega_origen=guia_dict["id_bodega_origen"],
                    id_bodega_destino=guia_dict["id_bodega_destino"],
                    id_transportista=guia_dict["id_transportista"],
                    peso_kg=guia_dict["peso_kg"],
                    volumen_m3=guia_dict["volumen_m3"],
                    estado_actual=guia_dict["estado_actual"],
                    fecha_entrega_real=guia_dict["fecha_entrega_real"],
                )
                try:
                    notificar_entrega_liquidacion(
                        base_url=settings.LIQUIDACION_URL,
                        payload=liquidacion_payload,
                        timeout=settings.LIQUIDACION_TIMEOUT,
                    )
                except LiquidacionClientError as exc:
                    logger.error(
                        "Fallo al notificar a ms-liquidacion para id_guia=%s (%s): %s",
                        guia_dict["id_guia"],
                        guia_dict["codigo_rastreo"],
                        exc,
                    )

        return guia_dict
    except HTTPException:
        raise
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(status_code=400, detail=str(exc.orig))


@router.get("/{id_guia}/historial")
def historial_guia(id_guia: int, db: Session = Depends(get_db)):
    rows = db.execute(
        text("""
            SELECT * FROM historial_estados
            WHERE id_guia = :id_guia
            ORDER BY fecha_cambio ASC, id_historial ASC
        """),
        {"id_guia": id_guia},
    ).mappings().all()
    return [dict(r) for r in rows]
