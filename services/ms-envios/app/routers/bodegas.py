from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.db import get_db
from app.routers.guias import validar_transportista
from app.schemas import BodegaCreate, DespachoLoteRequest

router = APIRouter(prefix="/bodegas", tags=["Bodegas"])


@router.get("")
def listar_bodegas(db: Session = Depends(get_db)):
    rows = db.execute(
        text("SELECT * FROM bodegas ORDER BY id_bodega")
    ).mappings().all()
    return [dict(r) for r in rows]


@router.post("", status_code=201)
def crear_bodega(payload: BodegaCreate, db: Session = Depends(get_db)):
    try:
        row = db.execute(
            text("""
                INSERT INTO bodegas (nombre, ciudad, capacidad_maxima)
                VALUES (:nombre, :ciudad, :capacidad_maxima)
                RETURNING *
            """),
            payload.model_dump(),
        ).mappings().first()
        db.commit()
        return dict(row)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(status_code=400, detail=str(exc.orig))


@router.post("/{id_bodega}/despachar")
def despachar_lote(id_bodega: int, payload: DespachoLoteRequest, db: Session = Depends(get_db)):
    validar_transportista(payload.id_transportista)
    try:
        db.execute(
            text("CALL sp_despachar_lote_bodega(:id_bodega, :id_transportista)"),
            {"id_bodega": id_bodega, "id_transportista": payload.id_transportista},
        )
        db.commit()
        return {
            "mensaje": "Lote despachado correctamente a EN_RUTA",
            "id_bodega": id_bodega,
            "id_transportista": payload.id_transportista,
        }
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(status_code=400, detail=str(exc.orig))