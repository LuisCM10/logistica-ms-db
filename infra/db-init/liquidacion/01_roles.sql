-- =============================================================================
-- db-liquidacion: Roles RBAC y Usuarios Técnicos
-- =============================================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_admin_dba') THEN
        CREATE ROLE rol_admin_dba;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_app_escritura') THEN
        CREATE ROLE rol_app_escritura;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_auditor_lectura') THEN
        CREATE ROLE rol_auditor_lectura;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'usr_ms_liquidacion') THEN
        CREATE USER usr_ms_liquidacion WITH LOGIN PASSWORD 'pass_liquidacion_2026';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'usr_auditor') THEN
        CREATE USER usr_auditor WITH LOGIN PASSWORD 'pass_auditor_2026';
    END IF;

    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'dba_admin') THEN
        GRANT rol_admin_dba TO dba_admin;
    END IF;
END$$;

GRANT rol_app_escritura TO usr_ms_liquidacion;
GRANT rol_auditor_lectura TO usr_auditor;

GRANT ALL PRIVILEGES ON SCHEMA public TO rol_admin_dba;
GRANT USAGE ON SCHEMA public TO rol_app_escritura, rol_auditor_lectura;

-- Permite ejecutar funciones y procedimientos futuros creados en 03_objetos.sql
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT EXECUTE ON FUNCTIONS TO rol_app_escritura;

-- Configura contraseñas técnicas desde el entorno de Docker durante el primer arranque.
\getenv app_db_password APP_DB_PASSWORD
\getenv auditor_db_password AUDITOR_DB_PASSWORD
\if :{?app_db_password}
ALTER ROLE usr_ms_liquidacion PASSWORD :'app_db_password';
\endif
\if :{?auditor_db_password}
ALTER ROLE usr_auditor PASSWORD :'auditor_db_password';
\endif
