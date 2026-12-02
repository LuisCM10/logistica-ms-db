from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.db import get_db, SessionLocal
from app.config import settings
from app.internal import call, require_internal
from app.clients.liquidacion import notificar_entrega_liquidacion
from app.schemas import GuiaCreate, GuiaEstadoUpdate

router = APIRouter(tags=["Guias"])

def validar_transportista(id_transportista):
    carriers = call("GET", settings.LIQUIDACION_URL + "/transportistas")
    if not any(c["id_transportista"] == id_transportista and c["activo"] for c in carriers):
        raise HTTPException(400, "Transportista inexistente o inactivo")

def datos_guia(db, id_guia):
    return db.execute(text("""SELECT g.*, o.ciudad AS origen_ciudad, d.ciudad AS destino_ciudad
        FROM guias g LEFT JOIN bodegas o ON o.id_bodega=g.id_bodega_origen
        LEFT JOIN bodegas d ON d.id_bodega=g.id_bodega_destino WHERE g.id_guia=:id"""), {"id":id_guia}).mappings().first()

def sincronizar_entrega(db, id_guia):
    pending = db.execute(text("SELECT * FROM entregas_pendientes WHERE id_guia=:id FOR UPDATE"), {"id":id_guia}).mappings().first()
    if not pending:
        return {"sincronizada": None, "error": "Entrega histórica sin evento pendiente"}
    if pending["sincronizada"]:
        db.commit(); return {"sincronizada": True, "error": None}
    guia = datos_guia(db,id_guia)
    try:
        notificar_entrega_liquidacion(settings.LIQUIDACION_URL, {k: str(guia[k]) if k in ("peso_kg","volumen_m3") else guia[k] for k in ("codigo_rastreo","id_transportista","origen_ciudad","destino_ciudad","peso_kg","volumen_m3","express")})
        ok, error = True, None
    except HTTPException as exc:
        ok, error = False, str(exc.detail)
    db.execute(text("UPDATE entregas_pendientes SET sincronizada=:ok,error=:error,actualizado=now() WHERE id_guia=:id"), {"ok":ok,"error":error,"id":id_guia})
    db.commit()
    return {"sincronizada":ok,"error":error}

@router.get("/guias")
def listar_guias(db: Session = Depends(get_db)):
    return [dict(x) for x in db.execute(text("SELECT g.*, e.sincronizada AS liquidacion_sincronizada,e.error AS liquidacion_error FROM guias g LEFT JOIN entregas_pendientes e USING(id_guia) ORDER BY g.id_guia DESC")).mappings()]

@router.get("/internal/guias/{codigo}", dependencies=[Depends(require_internal)])
def consultar_guia(codigo: str):
    with SessionLocal() as db:
        id_guia = db.execute(text("SELECT id_guia FROM guias WHERE codigo_rastreo=:codigo"), {"codigo":codigo}).scalar_one_or_none()
        if id_guia is None: raise HTTPException(404,"Guía no encontrada")
        return dict(datos_guia(db,id_guia))

@router.post("/guias",status_code=201)
def crear_guia(payload: GuiaCreate, db: Session = Depends(get_db)):
    validar_transportista(payload.id_transportista)
    try:
        row = db.execute(text("""INSERT INTO guias(codigo_rastreo,id_bodega_origen,id_bodega_destino,id_transportista,peso_kg,volumen_m3,estado_actual,fecha_entrega_estimada,express)
        VALUES(:codigo_rastreo,:id_bodega_origen,:id_bodega_destino,:id_transportista,:peso_kg,:volumen_m3,:estado_actual,:fecha_entrega_estimada,:express) RETURNING *"""),payload.model_dump()).mappings().one()
        db.commit(); return dict(row)
    except SQLAlchemyError as exc:
        db.rollback(); raise HTTPException(400,str(getattr(exc.orig,'diag',None).message_primary if getattr(exc.orig,'diag',None) else exc.orig)) from exc

@router.patch("/guias/{id_guia}/estado")
def actualizar_estado_guia(id_guia: int,payload: GuiaEstadoUpdate,db: Session=Depends(get_db)):
    try:
        row = db.execute(text("""UPDATE guias SET estado_actual=:estado_actual, id_bodega_destino=COALESCE(:id_bodega_destino,id_bodega_destino), fecha_entrega_real=COALESCE(:fecha_entrega_real,fecha_entrega_real) WHERE id_guia=:id RETURNING *"""),{**payload.model_dump(),"id":id_guia}).mappings().first()
        if not row: raise HTTPException(404,"Guía no encontrada")
        db.commit(); data=dict(row)
        if data['estado_actual']=='ENTREGADO':
            result=sincronizar_entrega(db,id_guia)
            data.update(liquidacion_sincronizada=result['sincronizada'],liquidacion_error=result['error'])
        return data
    except SQLAlchemyError as exc:
        db.rollback(); raise HTTPException(400,str(exc.orig)) from exc

@router.post("/guias/{id_guia}/sincronizar")
def reintentar(id_guia:int,db:Session=Depends(get_db)):
    result=sincronizar_entrega(db,id_guia)
    if result['sincronizada'] is not True: raise HTTPException(409,result['error'])
    return result

@router.get("/guias/{id_guia}/historial")
def historial_guia(id_guia:int,db:Session=Depends(get_db)):
    return [dict(x) for x in db.execute(text("SELECT * FROM historial_estados WHERE id_guia=:id ORDER BY fecha_cambio,id_historial"),{"id":id_guia}).mappings()]
