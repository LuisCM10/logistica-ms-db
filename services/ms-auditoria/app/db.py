from fastapi import HTTPException
import psycopg
from psycopg.rows import dict_row
from app.config import settings

VALID_ROLES = {"operador", "liquidador", "auditor"}

DB_TARGETS = {
    "envios": ("DB_ENVIOS_HOST", "DB_ENVIOS_NAME"),
    "liquidacion": ("DB_LIQUIDACION_HOST", "DB_LIQUIDACION_NAME"),
    "incidencias": ("DB_INCIDENCIAS_HOST", "DB_INCIDENCIAS_NAME"),
}

ROLE_CREDENTIALS = {
    ("envios", "auditor"): ("USR_AUDITOR", "PASS_AUDITOR"),
    ("liquidacion", "auditor"): ("USR_AUDITOR", "PASS_AUDITOR"),
    ("incidencias", "auditor"): ("USR_AUDITOR", "PASS_AUDITOR"),
    ("envios", "operador"): ("USR_MS_ENVIOS", "PASS_MS_ENVIOS"),
    ("incidencias", "operador"): ("USR_MS_INCIDENCIAS", "PASS_MS_INCIDENCIAS"),
    ("liquidacion", "operador"): ("USR_AUDITOR", "PASS_AUDITOR"),
    ("liquidacion", "liquidador"): ("USR_MS_LIQUIDACION", "PASS_MS_LIQUIDACION"),
    ("envios", "liquidador"): ("USR_AUDITOR", "PASS_AUDITOR"),
    ("incidencias", "liquidador"): ("USR_AUDITOR", "PASS_AUDITOR"),
}


def resolve_role(x_db_role: str | None) -> str:
    """Valida el perfil recibido en X-DB-Role contra la lista blanca."""
    role = (x_db_role or "auditor").strip().lower()
    if role not in VALID_ROLES:
        raise HTTPException(
            status_code=400,
            detail=f"Perfil X-DB-Role invalido: '{x_db_role}'. Valores permitidos: operador, liquidador, auditor.",
        )
    return role


def open_connection(db_key: str, role: str):
    """Abre una conexion psycopg usando la cuenta restringida correspondiente al perfil."""
    if db_key not in DB_TARGETS:
        raise HTTPException(status_code=400, detail=f"Base de datos desconocida: '{db_key}'.")

    host_attr, name_attr = DB_TARGETS[db_key]
    user_attr, pass_attr = ROLE_CREDENTIALS[(db_key, role)]

    db_host = getattr(settings, host_attr)
    db_name = getattr(settings, name_attr)
    db_user = getattr(settings, user_attr)
    db_password = getattr(settings, pass_attr)

    conn = psycopg.connect(
        host=db_host,
        port=settings.DB_PORT,
        dbname=db_name,
        user=db_user,
        password=db_password,
        row_factory=dict_row,
        connect_timeout=5,
    )
    return conn, db_user, db_host, db_name


def pg_error_detail(exc: psycopg.Error) -> str:
    """Extrae el mensaje nativo lanzado por PostgreSQL sin enmascararlo."""
    primary = getattr(getattr(exc, "diag", None), "message_primary", None)
    if primary:
        return primary
    return str(exc).strip()
