from fastapi import FastAPI, Header, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
import psycopg
from app.db import DB_TARGETS, open_connection, pg_error_detail, resolve_role
from app.schemas import TestPermisoRequest

app = FastAPI(
    title="Auditoria y Seguridad RBAC",
    version="1.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

TEST_OPERATIONS: dict[tuple[str, str], tuple[str, str]] = {
    ("incidencias", "delete_auditoria"): (
        "DELETE FROM auditoria_incidencias WHERE id_audit = 1",
        "Intentar borrar registro de auditoria_incidencias",
    ),
    ("incidencias", "insert_incidencia"): (
        (
            "INSERT INTO incidencias (codigo_rastreo, id_transportista, id_tipo, descripcion) "
            "VALUES ('TEST-RBAC-UI', 1, 1, 'Simulacion RBAC')"
        ),
        "Intentar insertar nueva incidencia",
    ),
    ("incidencias", "select_vista"): (
        "SELECT COUNT(*) AS total FROM vw_bitacora_auditoria",
        "Consultar vista de solo lectura vw_bitacora_auditoria",
    ),
    ("envios", "delete_historial"): (
        "DELETE FROM historial_estados WHERE id_historial = 1",
        "Intentar borrar trazabilidad en historial_estados",
    ),
    ("envios", "insert_bodega"): (
        (
            "INSERT INTO bodegas (nombre, ciudad, capacidad_maxima) "
            "VALUES ('TEST-RBAC-UI', 'Barranquilla', 1)"
        ),
        "Intentar crear una bodega",
    ),
    ("envios", "select_vista"): (
        "SELECT COUNT(*) AS total FROM vw_resumen_bodegas_guias",
        "Consultar vista de solo lectura vw_resumen_bodegas_guias",
    ),
    ("liquidacion", "insert_transportista"): (
        "INSERT INTO transportistas (nombre, documento) VALUES ('TEST-RBAC-UI', 'DOC-RBAC-UI')",
        "Intentar registrar un transportista",
    ),
    ("liquidacion", "delete_liquidacion"): (
        "DELETE FROM liquidaciones WHERE id_liquidacion = 1",
        "Intentar borrar una liquidacion",
    ),
    ("liquidacion", "select_vista"): (
        "SELECT COUNT(*) AS total FROM vw_estado_cuenta_transportista",
        "Consultar vista de solo lectura vw_estado_cuenta_transportista",
    ),
}

PRIVILEGES_QUERY = """
    SELECT
        c.relname AS objeto,
        CASE c.relkind WHEN 'v' THEN 'VIEW' ELSE 'TABLE' END AS tipo,
        has_table_privilege(current_user, c.oid, 'SELECT') AS puede_select,
        has_table_privilege(current_user, c.oid, 'INSERT') AS puede_insert,
        has_table_privilege(current_user, c.oid, 'UPDATE') AS puede_update,
        has_table_privilege(current_user, c.oid, 'DELETE') AS puede_delete
    FROM pg_catalog.pg_class c
    JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relkind IN ('r', 'v')
    ORDER BY tipo, objeto
"""


@app.get("/health")
def health():
    conn, _, _, _ = open_connection("incidencias", "auditor")
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT 1")
        return {"status": "ok", "service": "ms-auditoria"}
    finally:
        conn.close()


@app.get("/auditoria")
def obtener_auditoria(x_db_role: str | None = Header(default=None, alias="X-DB-Role")):
    """Consulta la bitacora de auditoria y vistas consolidadas segun el rol activo."""
    role = resolve_role(x_db_role)

    conn_inc, user_inc, _, _ = open_connection("incidencias", role)
    try:
        with conn_inc.cursor() as cur:
            cur.execute("SELECT * FROM vw_bitacora_auditoria LIMIT 100")
            bitacora = cur.fetchall()
    except psycopg.Error as exc:
        raise HTTPException(status_code=403, detail=pg_error_detail(exc))
    finally:
        conn_inc.close()

    conn_env, user_env, _, _ = open_connection("envios", role)
    try:
        with conn_env.cursor() as cur:
            cur.execute("SELECT * FROM vw_resumen_bodegas_guias")
            resumen_bodegas = cur.fetchall()
            cur.execute(
                """
                SELECT id_historial, id_guia, estado_anterior, estado_nuevo,
                       observacion, usuario_bd, fecha_cambio
                FROM historial_estados
                ORDER BY fecha_cambio DESC, id_historial DESC
                LIMIT 50
                """
            )
            historial_envios = cur.fetchall()
    except psycopg.Error as exc:
        raise HTTPException(status_code=403, detail=pg_error_detail(exc))
    finally:
        conn_env.close()

    conn_liq, user_liq, _, _ = open_connection("liquidacion", role)
    try:
        with conn_liq.cursor() as cur:
            cur.execute("SELECT * FROM vw_estado_cuenta_transportista")
            estado_cuenta = cur.fetchall()
    except psycopg.Error as exc:
        raise HTTPException(status_code=403, detail=pg_error_detail(exc))
    finally:
        conn_liq.close()

    return {
        "perfil_solicitado": role,
        "usuario_bd_incidencias": user_inc,
        "usuario_bd_envios": user_env,
        "usuario_bd_liquidacion": user_liq,
        "bitacora_auditoria": bitacora,
        "historial_envios": historial_envios,
        "resumen_bodegas": resumen_bodegas,
        "estado_cuenta_transportistas": estado_cuenta,
    }


@app.get("/auditoria/diagnostico")
def diagnostico_permisos(x_db_role: str | None = Header(default=None, alias="X-DB-Role")):
    """Inspecciona en vivo el usuario y privilegios efectivos de PostgreSQL en las 3 BDs."""
    role = resolve_role(x_db_role)
    motores = []

    for db_key in DB_TARGETS:
        conn, _, db_host, _ = open_connection(db_key, role)
        try:
            with conn.cursor() as cur:
                cur.execute("SELECT current_user AS usuario_bd, current_database() AS base_datos")
                identidad = cur.fetchone()
                cur.execute(
                    """
                    SELECT r.rolname
                    FROM pg_roles r
                    JOIN pg_auth_members m ON m.roleid = r.oid
                    JOIN pg_roles u ON u.oid = m.member
                    WHERE u.rolname = current_user
                    ORDER BY r.rolname
                    """
                )
                roles_asignados = [row["rolname"] for row in cur.fetchall()]
                cur.execute(PRIVILEGES_QUERY)
                objetos = cur.fetchall()

            motores.append(
                {
                    "dominio": db_key,
                    "servidor": db_host,
                    "base_datos": identidad["base_datos"],
                    "usuario_bd": identidad["usuario_bd"],
                    "roles_asignados": roles_asignados,
                    "objetos": objetos,
                }
            )
        finally:
            conn.close()

    return {"perfil_solicitado": role, "motores": motores}


@app.post("/auditoria/test-permisos")
def probar_permisos(
    payload: TestPermisoRequest,
    x_db_role: str | None = Header(default=None, alias="X-DB-Role"),
):
    """Ejecuta una operacion SQL controlada en transaccion revertida para demostrar RBAC."""
    role = resolve_role(x_db_role)
    spec = TEST_OPERATIONS.get((payload.db, payload.operacion))
    if not spec:
        raise HTTPException(
            status_code=400,
            detail=f"La operacion '{payload.operacion}' no corresponde a la base '{payload.db}'.",
        )

    sql_stmt, descripcion = spec
    conn, db_user, _, db_name = open_connection(payload.db, role)
    try:
        with conn.cursor() as cur:
            cur.execute(sql_stmt)
            resultado = cur.fetchone() if cur.description else None
        conn.rollback()
        return {
            "permitido": True,
            "bloqueado": False,
            "revertido": True,
            "perfil_solicitado": role,
            "usuario_bd": db_user,
            "db": payload.db,
            "base_datos": db_name,
            "operacion": payload.operacion,
            "descripcion": descripcion,
            "mensaje": "Operacion permitida por PostgreSQL (transaccion revertida para no alterar datos).",
            "resultado": resultado,
        }
    except psycopg.errors.InsufficientPrivilege as exc:
        conn.rollback()
        return JSONResponse(
            status_code=403,
            content={
                "detail": pg_error_detail(exc),
                "pgcode": exc.sqlstate,
                "permitido": False,
                "bloqueado": True,
                "perfil_solicitado": role,
                "usuario_bd": db_user,
                "db": payload.db,
                "base_datos": db_name,
                "operacion": payload.operacion,
                "descripcion": descripcion,
            },
        )
    except psycopg.Error as exc:
        conn.rollback()
        return JSONResponse(
            status_code=400,
            content={
                "detail": pg_error_detail(exc),
                "pgcode": exc.sqlstate,
                "permitido": False,
                "bloqueado": True,
                "perfil_solicitado": role,
                "usuario_bd": db_user,
                "db": payload.db,
                "base_datos": db_name,
                "operacion": payload.operacion,
                "descripcion": descripcion,
            },
        )
    finally:
        conn.close()

from app.auth import install_auth
install_auth(app)
