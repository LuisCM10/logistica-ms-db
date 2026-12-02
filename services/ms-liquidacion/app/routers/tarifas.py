from fastapi import APIRouter, Depends, Query
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.db import get_db, raise_pg_http_error
from app.schemas import TarifaCreate

router = APIRouter(prefix="/tarifas", tags=["Tarifas"])


@router.get("")
def listar_tarifas(db: Session = Depends(get_db)):
    try:
        rows = db.execute(
            text("SELECT * FROM tarifas_zona ORDER BY id_tarifa ASC")
        ).mappings().all()
        return [dict(r) for r in rows]
    except SQLAlchemyError as exc:
        raise_pg_http_error(exc)


@router.post("", status_code=201)
def crear_tarifa(payload: TarifaCreate, db: Session = Depends(get_db)):
    try:
        row = db.execute(
            text("""
                INSERT INTO tarifas_zona (
                    origen_ciudad, destino_ciudad, tarifa_base, costo_por_kg, recargo_express
                )
                VALUES (
                    :origen_ciudad, :destino_ciudad, :tarifa_base, :costo_por_kg, :recargo_express
                )
                RETURNING *
            """),
            {
                "origen_ciudad": payload.origen_ciudad.strip(),
                "destino_ciudad": payload.destino_ciudad.strip(),
                "tarifa_base": payload.tarifa_base,
                "costo_por_kg": payload.costo_por_kg,
                "recargo_express": payload.recargo_express,
            },
        ).mappings().first()
        db.commit()
        return dict(row)
    except SQLAlchemyError as exc:
        db.rollback()
        raise_pg_http_error(exc)


@router.get("/cotizar")
def cotizar_flete(
    origen: str = Query(..., min_length=2, max_length=80),
    destino: str = Query(..., min_length=2, max_length=80),
    peso_kg: float = Query(..., gt=0),
    volumen_m3: float = Query(0.0, ge=0),
    express: bool = Query(False),
    db: Session = Depends(get_db),
):
    try:
        valor_flete = db.execute(
            text("""
                SELECT fn_calcular_flete(
                    CAST(:origen AS VARCHAR),
                    CAST(:destino AS VARCHAR),
                    CAST(:peso_kg AS NUMERIC),
                    CAST(:volumen_m3 AS NUMERIC), :express
                ) AS valor_flete
            """),
            {
                "origen": origen.strip(),
                "destino": destino.strip(),
                "peso_kg": peso_kg,
                "volumen_m3": volumen_m3,
                "express": express,
            },
        ).scalar_one()

        tarifa = db.execute(
            text("""
                SELECT tarifa_base, costo_por_kg, recargo_express
                FROM tarifas_zona
                WHERE LOWER(TRIM(origen_ciudad)) = LOWER(TRIM(:origen))
                  AND LOWER(TRIM(destino_ciudad)) = LOWER(TRIM(:destino))
            """),
            {"origen": origen.strip(), "destino": destino.strip()},
        ).mappings().first()

        peso_volumetrico = round(volumen_m3 * 250.0, 2)
        peso_cobrable = round(max(peso_kg, peso_volumetrico), 2)
        return {
            "origen": origen.strip(),
            "destino": destino.strip(),
            "peso_kg": peso_kg,
            "volumen_m3": volumen_m3,
            "peso_volumetrico": peso_volumetrico,
            "peso_cobrable": peso_cobrable,
            "criterio_peso": "volumetrico" if peso_volumetrico > peso_kg else "fisico",
            "tarifa_base": float(tarifa["tarifa_base"]) if tarifa else 0.0,
            "costo_por_kg": float(tarifa["costo_por_kg"]) if tarifa else 0.0,
            "valor_flete": float(valor_flete),
            "express": express,
            "recargo_express": float(tarifa["recargo_express"]) if express and tarifa else 0.0,
        }
    except SQLAlchemyError as exc:
        raise_pg_http_error(exc)
