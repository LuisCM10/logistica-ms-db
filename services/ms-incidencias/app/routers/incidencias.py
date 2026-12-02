import logging
from fastapi import APIRouter, Depends, HTTPException, Path
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.config import settings
from app.db import get_db
from app.schemas import IncidenciaCreate
from uuid import uuid4
from urllib.parse import quote
from app.internal import call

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


def reservar(codigo):
    token=uuid4().hex
    call("POST", settings.LIQUIDACION_URL+"/internal/incidencias/"+quote(codigo,safe="")+"/reservar",json={"token":token})
    return token

def confirmar(db,codigo,token):
    estado=db.execute(text("""SELECT COALESCE(bool_or(t.requiere_bloqueo_pago AND i.estado<>'RESUELTA'),false) AS bloqueada,
       LEAST(100,COALESCE(sum(t.porcentaje_penalizacion),0)) AS porcentaje FROM incidencias i JOIN tipos_incidencia t USING(id_tipo) WHERE codigo_rastreo=:codigo"""),{"codigo":codigo}).mappings().one()
    try:
        call("POST",settings.LIQUIDACION_URL+"/internal/incidencias/"+quote(codigo,safe="")+"/confirmar",json={"token":token,"bloqueada":estado['bloqueada'],"porcentaje":str(estado['porcentaje'])})
        return {"sincronizada":True,"error":None}
    except HTTPException as exc:
        return {"sincronizada":False,"error":str(exc.detail)}

def finalizar(db,codigo,token,row):
    # Commit local first; financial reservation stays retained until authoritative confirmation.
    db.commit()
    bloquear_codigo(db,codigo)
    result=confirmar(db,codigo,token)
    db.commit()
    return {**dict(row),**result}

@router.post("/incidencias",status_code=201)
def crear_incidencia(payload:IncidenciaCreate,db:Session=Depends(get_db)):
    try:
        bloquear_codigo(db,payload.codigo_rastreo)
        guia=call("GET",settings.ENVIOS_URL+"/internal/guias/"+quote(payload.codigo_rastreo,safe=""))
        if guia['id_transportista']!=payload.id_transportista or guia['estado_actual'] not in ('EN_RUTA','ENTREGADO'):
            raise HTTPException(409,"La guía debe estar en ruta o entregada y corresponder al transportista")
        tipo=db.execute(text("SELECT id_tipo FROM tipos_incidencia WHERE id_tipo=:id"),{"id":payload.id_tipo}).scalar_one_or_none()
        if tipo is None: raise HTTPException(404,"Tipo no encontrado")
        token=reservar(payload.codigo_rastreo)
        row=db.execute(text("INSERT INTO incidencias(codigo_rastreo,id_transportista,id_tipo,descripcion) VALUES(:codigo_rastreo,:id_transportista,:id_tipo,:descripcion) RETURNING *"),payload.model_dump()).mappings().one()
        return finalizar(db,payload.codigo_rastreo,token,row)
    except HTTPException:
        db.rollback(); raise
    except SQLAlchemyError as exc:
        db.rollback(); logger.exception("Error registrando incidencia"); raise HTTPException(500,"No se pudo guardar la incidencia; reconcilie la guía") from exc

@router.patch("/incidencias/{id_incidencia}/resolver")
def resolver_incidencia(id_incidencia:int=Path(gt=0),db:Session=Depends(get_db)):
    try:
        codigo=db.execute(text("SELECT codigo_rastreo FROM incidencias WHERE id_incidencia=:id"),{"id":id_incidencia}).scalar_one_or_none()
        if codigo is None: raise HTTPException(404,"Incidencia no encontrada")
        bloquear_codigo(db,codigo)
        actual=db.execute(text("SELECT * FROM incidencias WHERE id_incidencia=:id FOR UPDATE"),{"id":id_incidencia}).mappings().one()
        token=reservar(codigo)
        row=actual if actual['estado']=='RESUELTA' else db.execute(text("UPDATE incidencias SET estado='RESUELTA',fecha_resolucion=now() WHERE id_incidencia=:id RETURNING *"),{"id":id_incidencia}).mappings().one()
        return finalizar(db,codigo,token,row)
    except HTTPException:
        db.rollback(); raise
    except SQLAlchemyError as exc:
        db.rollback(); logger.exception("Error resolviendo incidencia"); raise HTTPException(500,"No se pudo resolver; reconcilie la guía") from exc

@router.post("/reconciliar/{codigo}")
def reconciliar(codigo:str,db:Session=Depends(get_db)):
    bloquear_codigo(db,codigo)
    call("GET",settings.ENVIOS_URL+"/internal/guias/"+quote(codigo,safe=""))
    token=reservar(codigo)
    result=confirmar(db,codigo,token)
    db.commit()
    if not result['sincronizada']: raise HTTPException(503,result['error'])
    return result


@router.patch("/incidencias/{id_incidencia}/revision")
def revisar(id_incidencia:int=Path(gt=0),db:Session=Depends(get_db)):
    codigo=db.execute(text("SELECT codigo_rastreo FROM incidencias WHERE id_incidencia=:id"),{"id":id_incidencia}).scalar_one_or_none()
    if codigo is None: raise HTTPException(404,"Incidencia no encontrada")
    bloquear_codigo(db,codigo)
    row=db.execute(text("UPDATE incidencias SET estado='EN_REVISION' WHERE id_incidencia=:id AND estado='ABIERTA' RETURNING *"),{"id":id_incidencia}).mappings().first()
    if not row: raise HTTPException(409,"Solo una incidencia abierta puede pasar a revisión")
    db.commit(); return dict(row)
