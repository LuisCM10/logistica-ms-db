from fastapi import FastAPI, Depends, HTTPException
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
from app.db import get_db
from app.routers import incidencias

app = FastAPI(title="Incidencias - Logistica y Auditoria", version="1.0.0")


@app.get("/health")
def health(db: Session = Depends(get_db)):
    try:
        db.execute(text("SELECT 1 FROM incidencias LIMIT 1"))
        return {"status": "ok", "service": "ms-incidencias"}
    except SQLAlchemyError as exc:
        raise HTTPException(503, "Base de incidencias no disponible.") from exc


app.include_router(incidencias.router)

from app.auth import install_auth
install_auth(app)
