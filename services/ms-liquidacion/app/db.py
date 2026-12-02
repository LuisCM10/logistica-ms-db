from fastapi import Header, HTTPException, Request
from sqlalchemy import create_engine
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import sessionmaker
from app.config import settings

VALID_ROLES = {"operador", "liquidador", "auditor"}

app_engine = create_engine(settings.database_url, pool_pre_ping=True)
AppSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=app_engine)

auditor_engine = (
    create_engine(
        settings.build_database_url(settings.USR_AUDITOR, settings.PASS_AUDITOR),
        pool_pre_ping=True,
    )
    if settings.USR_AUDITOR and settings.PASS_AUDITOR
    else None
)
AuditorSessionLocal = (
    sessionmaker(autocommit=False, autoflush=False, bind=auditor_engine)
    if auditor_engine is not None
    else None
)


def get_db(request: Request, x_db_role: str | None = Header(default=None, alias="X-DB-Role")):
    role = (x_db_role or "liquidador").strip().lower()
    if role not in VALID_ROLES:
        raise HTTPException(
            status_code=400,
            detail=f"Perfil X-DB-Role invalido: '{x_db_role}'. Valores permitidos: operador, liquidador, auditor.",
        )

    if request.method not in {"GET", "HEAD", "OPTIONS"} and role != "liquidador":
        raise HTTPException(403, "Solo Liquidador puede modificar este módulo")
    if role != "liquidador" and AuditorSessionLocal is None:
        raise HTTPException(503, "Cuenta de auditoría no configurada")

    session_factory = (
        AuditorSessionLocal
        if role != "liquidador" and AuditorSessionLocal is not None
        else AppSessionLocal
    )
    db = session_factory()
    try:
        yield db
    finally:
        db.close()


def get_app_db():
    db = AppSessionLocal()
    try:
        yield db
    finally:
        db.close()


def pg_error_detail(exc: SQLAlchemyError) -> str:
    """Extrae el mensaje nativo lanzado por PostgreSQL sin enmascararlo."""
    orig = getattr(exc, "orig", exc)
    primary = getattr(getattr(orig, "diag", None), "message_primary", None)
    if primary:
        return primary
    return str(orig).strip()


def raise_pg_http_error(exc: SQLAlchemyError) -> None:
    """Convierte errores nativos de PostgreSQL en HTTP 403 (RBAC) o 400 (regla de negocio)."""
    orig = getattr(exc, "orig", exc)
    sqlstate = getattr(orig, "sqlstate", None)
    status_code = 403 if sqlstate == "42501" else 400
    raise HTTPException(status_code=status_code, detail=pg_error_detail(exc)) from exc
