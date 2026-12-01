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
                    o.id_liquidacion
                FROM ordenes_pago_envio o
                JOIN transportistas t ON t.id_transportista = o.id_transportista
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
    try:
        valor_flete = payload.valor_flete
        if valor_flete is None:
            if (
                payload.origen_ciudad
                and payload.destino_ciudad
                and payload.peso_kg is not None
                and payload.volumen_m3 is not None
            ):
                valor_flete = db.execute(
                    text("""
                        SELECT fn_calcular_flete(
                            CAST(:origen AS VARCHAR),
                            CAST(:destino AS VARCHAR),
                            CAST(:peso_kg AS NUMERIC),
                            CAST(:volumen_m3 AS NUMERIC)
                        )
                    """),
                    {
                        "origen": payload.origen_ciudad.strip(),
                        "destino": payload.destino_ciudad.strip(),
                        "peso_kg": payload.peso_kg,
                        "volumen_m3": payload.volumen_m3,
                    },
                ).scalar_one()
            else:
                raise HTTPException(
                    status_code=400,
                    detail="Debe enviar valor_flete o los datos de ruta (origen_ciudad, destino_ciudad, peso_kg, volumen_m3).",
                )

        row = db.execute(
            text("""
                INSERT INTO ordenes_pago_envio (
                    codigo_rastreo, id_transportista, valor_flete, monto_multa, monto_bono
                )
                VALUES (
                    :codigo_rastreo, :id_transportista, :valor_flete, :monto_multa, :monto_bono
                )
                RETURNING *
            """),
            {
                "codigo_rastreo": payload.codigo_rastreo.strip(),
                "id_transportista": payload.id_transportista,
                "valor_flete": valor_flete,
                "monto_multa": payload.monto_multa,
                "monto_bono": payload.monto_bono,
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


def _actualizar_retencion(codigo_rastreo: str, nuevo_estado: str, db: Session):
    try:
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

        row = db.execute(
            text("""
                UPDATE ordenes_pago_envio
                SET estado_pago = :nuevo_estado
                WHERE id_orden = :id_orden
                RETURNING *
            """),
            {"nuevo_estado": nuevo_estado, "id_orden": actual["id_orden"]},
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
