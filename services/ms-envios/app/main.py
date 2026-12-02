from fastapi import FastAPI, Depends
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text
from sqlalchemy.orm import Session
from app.db import get_db
from app.routers import bodegas, guias

app = FastAPI(
    title="Envios - Logistica y Bodegas",
    version="1.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health(db: Session = Depends(get_db)):
    db.execute(text("SELECT 1"))
    return {"status": "ok", "service": "ms-envios"}


@app.get("/transportistas/{id_transportista}/cumplimiento")
def cumplimiento_transportista(id_transportista: int, db: Session = Depends(get_db)):
    porcentaje = db.execute(
        text("SELECT fn_porcentaje_cumplimiento(:id_transportista)"),
        {"id_transportista": id_transportista},
    ).scalar()
    evaluadas = db.execute(text("SELECT count(*) FROM guias WHERE id_transportista=:id AND estado_actual='ENTREGADO' AND fecha_entrega_estimada IS NOT NULL AND fecha_entrega_real IS NOT NULL"), {"id":id_transportista}).scalar_one()
    return {
        "entregas_evaluadas": evaluadas,
        "id_transportista": id_transportista,
        "porcentaje_cumplimiento": float(porcentaje or 0),
    }


app.include_router(bodegas.router)
app.include_router(guias.router)
from app.auth import install_auth
install_auth(app)

@app.get("/auth/session")
def session_check():
    return {"status":"ok"}
