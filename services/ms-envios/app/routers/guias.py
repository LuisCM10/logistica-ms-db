from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.db import get_db
from app.schemas import GuiaCreate, GuiaEstadoUpdate

router = APIRouter(prefix="/guias", tags=["Guias"])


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
        row = db.execute(
            text("""
                UPDATE guias
                SET estado_actual = :estado_actual,
                    fecha_entrega_real = COALESCE(:fecha_entrega_real, fecha_entrega_real)
                WHERE id_guia = :id_guia
                RETURNING *
            """),
            {
                "id_guia": id_guia,
                "estado_actual": payload.estado_actual,
                "fecha_entrega_real": payload.fecha_entrega_real,
            },
        ).mappings().first()

        if not row:
            raise HTTPException(status_code=404, detail="Guia no encontrada")

        db.commit()
        return dict(row)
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

