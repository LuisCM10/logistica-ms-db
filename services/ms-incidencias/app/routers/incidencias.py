import logging
from fastapi import APIRouter, Depends, HTTPException, Path
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.config import settings
from app.db import get_db
from app.schemas import IncidenciaCreate
from app.liquidacion import cambiar_retencion

router = APIRouter(tags=["Incidencias"])
logger = logging.getLogger(__name__)


def bloquear_codigo(db: Session, codigo: str):
    # Serializa las operaciones del API sobre una misma guía en esta BD.
    db.execute(text("SELECT pg_advisory_xact_lock(hashtextextended(:codigo, 0))"), {"codigo": codigo})


@router.get("/tipos-incidencia")
def listar_tipos(db: Session = Depends(get_db)):
    return [dict(r) for r in db.execute(text("SELECT * FROM tipos_incidencia ORDER BY id_tipo")).mappings()]


@router.get("/incidencias")
def listar_incidencias(db: Session = Depends(get_db)):
    rows = db.execute(text("""
        SELECT i.*, t.nombre AS tipo_incidencia, t.porcentaje_penalizacion,
               t.requiere_bloqueo_pago
        FROM incidencias i JOIN tipos_incidencia t USING (id_tipo)
        ORDER BY i.id_incidencia DESC
    """)).mappings()
    return [dict(r) for r in rows]


@router.post("/incidencias", status_code=201)
def crear_incidencia(payload: IncidenciaCreate, db: Session = Depends(get_db)):
    try:
        bloquear_codigo(db, payload.codigo_rastreo)
        tipo = db.execute(text("""
            SELECT requiere_bloqueo_pago FROM tipos_incidencia WHERE id_tipo = :id
        """), {"id": payload.id_tipo}).mappings().first()
        if tipo is None:
            raise HTTPException(404, "Tipo de incidencia no encontrado.")
        row = db.execute(text("""
            INSERT INTO incidencias (codigo_rastreo, id_transportista, id_tipo, descripcion)
            VALUES (:codigo_rastreo, :id_transportista, :id_tipo, :descripcion)
            RETURNING *
        """), payload.model_dump()).mappings().one()
        if tipo["requiere_bloqueo_pago"]:
            cambiar_retencion(settings.LIQUIDACION_URL, payload.codigo_rastreo, "retener")
        db.commit()
        return dict(row)
    except HTTPException:
        db.rollback()
        raise
    except SQLAlchemyError as exc:
        db.rollback()
        logger.exception("Error registrando incidencia")
        raise HTTPException(500, "No se pudo guardar la incidencia.") from exc


@router.patch("/incidencias/{id_incidencia}/resolver")
def resolver_incidencia(id_incidencia: int = Path(gt=0), db: Session = Depends(get_db)):
    try:
        codigo = db.execute(text("""
            SELECT codigo_rastreo FROM incidencias WHERE id_incidencia = :id
        """), {"id": id_incidencia}).scalar_one_or_none()
        if codigo is None:
            raise HTTPException(404, "Incidencia no encontrada.")
        bloquear_codigo(db, codigo)
        actual = db.execute(text("""
            SELECT i.*, t.requiere_bloqueo_pago
            FROM incidencias i JOIN tipos_incidencia t USING (id_tipo)
            WHERE i.id_incidencia = :id FOR UPDATE OF i
        """), {"id": id_incidencia}).mappings().one_or_none()
        if actual is None:
            raise HTTPException(404, "Incidencia no encontrada.")
        if actual["estado"] == "RESUELTA":
            db.commit()
            return dict(actual)
        row = db.execute(text("""
            UPDATE incidencias SET estado = 'RESUELTA', fecha_resolucion = NOW()
            WHERE id_incidencia = :id RETURNING *
        """), {"id": id_incidencia}).mappings().one()
        if actual["requiere_bloqueo_pago"]:
            pendientes = db.execute(text("""
                SELECT EXISTS (
                    SELECT 1 FROM incidencias i JOIN tipos_incidencia t USING (id_tipo)
                    WHERE i.codigo_rastreo = :codigo AND i.estado <> 'RESUELTA'
                    AND t.requiere_bloqueo_pago
                )
            """), {"codigo": codigo}).scalar_one()
            if not pendientes:
                cambiar_retencion(settings.LIQUIDACION_URL, codigo, "liberar")
        db.commit()
        return dict(row)
    except HTTPException:
        db.rollback()
        raise
    except SQLAlchemyError as exc:
        db.rollback()
        logger.exception("Error resolviendo incidencia")
        raise HTTPException(500, "No se pudo resolver la incidencia.") from exc
