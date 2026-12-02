from fastapi import Header, HTTPException, Request
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from app.config import settings

engine = create_engine(settings.database_url, pool_pre_ping=True)
SessionLocal = sessionmaker(bind=engine, autoflush=False)
AuditorLocal = sessionmaker(bind=create_engine(settings.database_url.set(username=settings.USR_AUDITOR, password=settings.PASS_AUDITOR), pool_pre_ping=True), autoflush=False)

def get_db(request: Request, x_db_role: str | None = Header(None, alias="X-DB-Role")):
    role = (x_db_role or "operador").strip().lower()
    if role not in {"operador", "liquidador", "auditor"}:
        raise HTTPException(400, "Perfil inválido")
    if request.method not in {"GET", "HEAD", "OPTIONS"} and role != "operador":
        raise HTTPException(403, "Solo Operador puede modificar este módulo")
    with (SessionLocal if role == "operador" else AuditorLocal)() as db:
        yield db
