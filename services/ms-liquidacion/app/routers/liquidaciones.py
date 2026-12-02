from datetime import date
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.db import get_db, raise_pg_http_error
from app.schemas import GenerarLiquidacionRequest, LiquidacionEstadoUpdate, TransportistaCreate

router = APIRouter(tags=["Liquidaciones"])


@router.get("/transportistas")
def listar_transportistas(db: Session = Depends(get_db)):
    try:
        rows = db.execute(
            text("SELECT * FROM transportistas ORDER BY id_transportista ASC")
        ).mappings().all()
        return [dict(r) for r in rows]
    except SQLAlchemyError as exc:
        raise_pg_http_error(exc)


@router.post("/transportistas", status_code=201)
def crear_transportista(payload:TransportistaCreate,db:Session=Depends(get_db)):
    try:
        row=db.execute(text("INSERT INTO transportistas(nombre,documento) VALUES(:nombre,:documento) RETURNING *"), {"nombre":payload.nombre.strip(),"documento":payload.documento.strip()}).mappings().one()
        db.commit(); return dict(row)
    except SQLAlchemyError as exc:
        db.rollback(); raise_pg_http_error(exc)

@router.get("/estado-cuenta")
def obtener_estado_cuenta(db: Session = Depends(get_db)):
    try:
        rows = db.execute(
            text("SELECT * FROM vw_estado_cuenta_transportista")
        ).mappings().all()
        return [dict(r) for r in rows]
    except SQLAlchemyError as exc:
        raise_pg_http_error(exc)


@router.get("/liquidaciones")
def listar_liquidaciones(db: Session = Depends(get_db)):
    try:
        rows = db.execute(
            text("""
                SELECT
                    l.id_liquidacion,
                    l.id_transportista,
                    t.nombre AS transportista_nombre,
                    l.fecha_corte,
                    l.total_bruto,
                    l.total_descuentos,
                    l.total_neto,
                    l.estado,
                    COUNT(o.id_orden) AS total_ordenes
                FROM liquidaciones l
                JOIN transportistas t ON t.id_transportista = l.id_transportista
                LEFT JOIN ordenes_pago_envio o ON o.id_liquidacion = l.id_liquidacion
                GROUP BY l.id_liquidacion, t.nombre
                ORDER BY l.id_liquidacion DESC
            """)
        ).mappings().all()
        return [dict(r) for r in rows]
    except SQLAlchemyError as exc:
        raise_pg_http_error(exc)


@router.post("/liquidaciones/generar", status_code=201)
def generar_liquidacion(payload: GenerarLiquidacionRequest, db: Session = Depends(get_db)):
    fecha_corte = payload.fecha_corte or date.today()
    try:
        db.execute(
            text("CALL sp_generar_liquidacion(:id_transportista, :fecha_corte)"),
            {
                "id_transportista": payload.id_transportista,
                "fecha_corte": fecha_corte,
            },
        )
        liquidacion = db.execute(
            text("""
                SELECT
                    l.*,
                    t.nombre AS transportista_nombre,
                    (SELECT COUNT(*) FROM ordenes_pago_envio o WHERE o.id_liquidacion = l.id_liquidacion) AS total_ordenes
                FROM liquidaciones l
                JOIN transportistas t ON t.id_transportista = l.id_transportista
                WHERE l.id_transportista = :id_transportista
                ORDER BY l.id_liquidacion DESC
                LIMIT 1
            """),
            {"id_transportista": payload.id_transportista},
        ).mappings().first()
        db.commit()
        return {
            "mensaje": f"Liquidacion #{liquidacion['id_liquidacion']} generada con {liquidacion['total_ordenes']} orden(es).",
            "liquidacion": dict(liquidacion),
        }
    except SQLAlchemyError as exc:
        db.rollback()
        raise_pg_http_error(exc)


@router.patch("/liquidaciones/{id_liquidacion}/estado")
def actualizar_estado_liquidacion(
    id_liquidacion: int,
    payload: LiquidacionEstadoUpdate,
    db: Session = Depends(get_db),
):
    try:
        row = db.execute(
            text("""
                UPDATE liquidaciones
                SET estado = :estado
                WHERE id_liquidacion = :id_liquidacion
                RETURNING *
            """),
            {"id_liquidacion": id_liquidacion, "estado": payload.estado},
        ).mappings().first()

        if not row:
            raise HTTPException(
                status_code=404,
                detail=f"Liquidacion #{id_liquidacion} no encontrada.",
            )

        db.commit()
        return dict(row)
    except HTTPException:
        db.rollback()
        raise
    except SQLAlchemyError as exc:
        db.rollback()
        raise_pg_http_error(exc)
