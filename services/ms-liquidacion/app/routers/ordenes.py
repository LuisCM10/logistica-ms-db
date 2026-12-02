from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.db import get_db, raise_pg_http_error
from app.schemas import OrdenCreate

router = APIRouter(prefix="/ordenes", tags=["Ordenes"])


@router.get("")
def listar_ordenes(
    estado_pago: str | None = Query(default=None),
    id_transportista: int | None = Query(default=None, gt=0),
    db: Session = Depends(get_db),
):
    try:
        conditions = []
        params: dict[str, object] = {}
        if estado_pago:
            conditions.append("o.estado_pago = :estado_pago")
            params["estado_pago"] = estado_pago.strip().upper()
        if id_transportista is not None:
            conditions.append("o.id_transportista = :id_transportista")
            params["id_transportista"] = id_transportista

        where_sql = f"WHERE {' AND '.join(conditions)}" if conditions else ""
        rows = db.execute(
            text(f"""
                SELECT
                    o.id_orden,
                    o.codigo_rastreo,
                    o.id_transportista,
                    t.nombre AS transportista_nombre,
                    o.valor_flete,
                    o.monto_multa,
                    o.monto_bono,
                    (o.valor_flete + o.monto_bono - o.monto_multa)::NUMERIC(12,2) AS neto_orden,
                    o.estado_pago,
                    o.id_liquidacion, o.retencion_manual, o.multa_incidencias,
                    COALESCE(i.pendiente,false) AS sincronizacion_pendiente, COALESCE(i.bloqueada,false) AS incidencia_bloqueante
                FROM ordenes_pago_envio o
                JOIN transportistas t ON t.id_transportista = o.id_transportista
                LEFT JOIN incidencia_estado i ON i.codigo_rastreo=o.codigo_rastreo
                {where_sql}
                ORDER BY o.id_orden DESC
            """),
            params,
        ).mappings().all()
        return [dict(r) for r in rows]
    except SQLAlchemyError as exc:
        raise_pg_http_error(exc)


@router.post("", status_code=201)
def crear_orden(payload: OrdenCreate, db: Session = Depends(get_db)):
    if payload.valor_flete is not None or payload.monto_multa or payload.monto_bono:
        raise HTTPException(400,"El valor de la orden se calcula automáticamente desde la guía y sus incidencias")
    from urllib.parse import quote
    from app.internal import call
    from app.config import settings
    from app.routers.integracion import crear_desde_entrega
    guia=call("GET",settings.ENVIOS_URL+"/internal/guias/"+quote(payload.codigo_rastreo.strip(),safe=""))
    if guia['estado_actual']!='ENTREGADO' or guia['id_transportista']!=payload.id_transportista:
        raise HTTPException(409,"La guía debe estar entregada y pertenecer al transportista")
    try:
        return crear_desde_entrega(OrdenCreate(**{k:guia[k] for k in ('codigo_rastreo','id_transportista','origen_ciudad','destino_ciudad','peso_kg','volumen_m3','express')}),db)
    except SQLAlchemyError as exc:
        db.rollback(); raise_pg_http_error(exc)


def _actualizar_retencion(codigo_rastreo: str, nuevo_estado: str, db: Session):
    from app.routers.integracion import lock_codigo
    try:
        lock_codigo(db,codigo_rastreo)
        actual = db.execute(
            text("""
                SELECT * FROM ordenes_pago_envio
                WHERE codigo_rastreo = :codigo_rastreo
                FOR UPDATE
            """),
            {"codigo_rastreo": codigo_rastreo},
        ).mappings().first()

        if not actual:
            raise HTTPException(
                status_code=404,
                detail=f"Orden con codigo_rastreo '{codigo_rastreo}' no encontrada.",
            )

        if actual["estado_pago"] == "LIQUIDADO":
            raise HTTPException(
                status_code=409,
                detail=f"La orden '{codigo_rastreo}' ya fue LIQUIDADA y no puede cambiar a {nuevo_estado}.",
            )

        if nuevo_estado == "PENDIENTE":
            bloqueo = db.execute(text("SELECT pendiente OR bloqueada FROM incidencia_estado WHERE codigo_rastreo=:codigo"), {"codigo":codigo_rastreo}).scalar_one_or_none()
            if bloqueo: raise HTTPException(409,"Existe incidencia bloqueante o sincronización pendiente")
        row = db.execute(
            text("""
                UPDATE ordenes_pago_envio
                SET estado_pago = :nuevo_estado, retencion_manual = :retencion_manual
                WHERE id_orden = :id_orden
                RETURNING *
            """),
            {
                "nuevo_estado": nuevo_estado,
                "retencion_manual": nuevo_estado == "RETENIDO",
                "id_orden": actual["id_orden"],
            },
        ).mappings().first()
        db.commit()
        return dict(row)
    except HTTPException:
        db.rollback()
        raise
    except SQLAlchemyError as exc:
        db.rollback()
        raise_pg_http_error(exc)


@router.patch("/{codigo_rastreo}/retener")
def retener_orden(codigo_rastreo: str, db: Session = Depends(get_db)):
    return _actualizar_retencion(codigo_rastreo, "RETENIDO", db)


@router.patch("/{codigo_rastreo}/liberar")
def liberar_orden(codigo_rastreo: str, db: Session = Depends(get_db)):
    return _actualizar_retencion(codigo_rastreo, "PENDIENTE", db)
