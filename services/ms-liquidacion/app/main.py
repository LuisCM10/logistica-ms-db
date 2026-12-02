from fastapi import FastAPI, Depends, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.db import get_app_db
from app.routers import liquidaciones, ordenes, tarifas, integracion

app = FastAPI(
    title="Liquidacion - Tarifas y Finanzas",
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
def health(db: Session = Depends(get_app_db)):
    try:
        db.execute(text("SELECT 1"))
        return {"status": "ok", "service": "ms-liquidacion"}
    except SQLAlchemyError as exc:
        raise HTTPException(
            status_code=503,
            detail="Base de liquidacion no disponible.",
        ) from exc


app.include_router(tarifas.router)
app.include_router(ordenes.router)
app.include_router(liquidaciones.router)

app.include_router(integracion.router)

from app.auth import install_auth
install_auth(app)
