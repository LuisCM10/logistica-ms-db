from decimal import Decimal
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.db import get_app_db, raise_pg_http_error
from app.internal import require_internal
from app.schemas import OrdenCreate

router=APIRouter(prefix="/internal",dependencies=[Depends(require_internal)],tags=["Integración interna"])

class Reserva(BaseModel):
    token: str = Field(min_length=1,max_length=100)
class Estado(Reserva):
    bloqueada: bool
    porcentaje: Decimal = Field(ge=0,le=100)

def lock_codigo(db,codigo):
    db.execute(text("SELECT pg_advisory_xact_lock(hashtextextended(:codigo,0))"),{"codigo":codigo})

def orden_actual(db,codigo):
    return db.execute(text("SELECT * FROM ordenes_pago_envio WHERE codigo_rastreo=:codigo FOR UPDATE"),{"codigo":codigo}).mappings().first()

def aplicar_estado(db,codigo,estado):
    db.execute(text("""UPDATE ordenes_pago_envio SET
      monto_multa=LEAST(valor_flete+monto_bono,GREATEST(monto_multa-multa_incidencias,0)+ROUND(valor_flete*:porcentaje/100,2)),
      multa_incidencias=LEAST(ROUND(valor_flete*:porcentaje/100,2),GREATEST(valor_flete+monto_bono-GREATEST(monto_multa-multa_incidencias,0),0)),
      estado_pago=CASE WHEN :retenida OR retencion_manual THEN 'RETENIDO' ELSE 'PENDIENTE' END
      WHERE codigo_rastreo=:codigo AND estado_pago<>'LIQUIDADO'"""),{"codigo":codigo,"porcentaje":estado['porcentaje'],"retenida":estado['pendiente'] or estado['bloqueada']})

@router.post("/incidencias/{codigo}/reservar")
def reservar(codigo:str,payload:Reserva,db:Session=Depends(get_app_db)):
    lock_codigo(db,codigo)
    actual=orden_actual(db,codigo)
    if actual and actual['estado_pago']=='LIQUIDADO': raise HTTPException(409,"Orden ya liquidada; no admite incidencias financieras")
    db.execute(text("""INSERT INTO incidencia_estado(codigo_rastreo,token,pendiente) VALUES(:codigo,:token,true)
      ON CONFLICT(codigo_rastreo) DO UPDATE SET token=excluded.token,pendiente=true"""),{"codigo":codigo,"token":payload.token})
    db.execute(text("UPDATE ordenes_pago_envio SET estado_pago='RETENIDO' WHERE codigo_rastreo=:codigo"),{"codigo":codigo})
    db.commit(); return {"reservada":True}

@router.post("/incidencias/{codigo}/confirmar")
def confirmar(codigo:str,payload:Estado,db:Session=Depends(get_app_db)):
    lock_codigo(db,codigo); actual=orden_actual(db,codigo)
    if actual and actual['estado_pago']=='LIQUIDADO': raise HTTPException(409,"Orden ya liquidada")
    row=db.execute(text("UPDATE incidencia_estado SET pendiente=false,bloqueada=:bloqueada,porcentaje=:porcentaje WHERE codigo_rastreo=:codigo AND token=:token RETURNING *"),{"codigo":codigo,**payload.model_dump()}).mappings().first()
    if not row: raise HTTPException(409,"Reserva reemplazada; sincronice de nuevo")
    aplicar_estado(db,codigo,row); db.commit(); return {"sincronizada":True}

def crear_desde_entrega(payload, db):
    codigo=payload.codigo_rastreo.strip(); lock_codigo(db,codigo)
    actual=orden_actual(db,codigo)
    if actual:
        if actual['id_transportista']!=payload.id_transportista: raise HTTPException(409,"Orden existente con otro transportista")
        db.commit(); return dict(actual)
    if not (payload.origen_ciudad and payload.destino_ciudad and payload.peso_kg and payload.volumen_m3 is not None):
        raise HTTPException(400,"Faltan datos de ruta")
    valor=db.execute(text("SELECT fn_calcular_flete(CAST(:origen AS varchar),CAST(:destino AS varchar),CAST(:peso AS numeric),CAST(:volumen AS numeric),:express)"),{"origen":payload.origen_ciudad,"destino":payload.destino_ciudad,"peso":payload.peso_kg,"volumen":payload.volumen_m3,"express":payload.express}).scalar_one()
    row=db.execute(text("INSERT INTO ordenes_pago_envio(codigo_rastreo,id_transportista,valor_flete) VALUES(:codigo,:carrier,:valor) RETURNING id_orden"),{"codigo":codigo,"carrier":payload.id_transportista,"valor":valor}).scalar_one()
    estado=db.execute(text("SELECT * FROM incidencia_estado WHERE codigo_rastreo=:codigo"),{"codigo":codigo}).mappings().first()
    if estado: aplicar_estado(db,codigo,estado)
    result=dict(orden_actual(db,codigo)); db.commit(); return result

@router.post("/desde-entrega",status_code=201)
def desde_entrega(payload:OrdenCreate,db:Session=Depends(get_app_db)):
    try: return crear_desde_entrega(payload,db)
    except SQLAlchemyError as exc:
        db.rollback(); raise_pg_http_error(exc)
