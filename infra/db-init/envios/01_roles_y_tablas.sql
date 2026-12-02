-- =============================================================================
-- db-envios: Roles RBAC, Usuarios, Esquema Base y Vista Resumen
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

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'usr_ms_envios') THEN
        CREATE USER usr_ms_envios WITH LOGIN PASSWORD 'pass_envios_2026';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'usr_auditor') THEN
        CREATE USER usr_auditor WITH LOGIN PASSWORD 'pass_auditor_2026';
    END IF;

    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'dba_admin') THEN
        GRANT rol_admin_dba TO dba_admin;
    END IF;
END$$;

GRANT rol_app_escritura TO usr_ms_envios;
GRANT rol_auditor_lectura TO usr_auditor;

GRANT ALL PRIVILEGES ON SCHEMA public TO rol_admin_dba;
GRANT USAGE ON SCHEMA public TO rol_app_escritura, rol_auditor_lectura;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT EXECUTE ON FUNCTIONS TO rol_app_escritura;

-- =============================================================================
-- Tablas operativas e historial inmutable (compatibles con 02_objetos.sql)
-- =============================================================================

CREATE TABLE IF NOT EXISTS bodegas (
    id_bodega SERIAL PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    ciudad VARCHAR(80) NOT NULL,
    capacidad_maxima INT NOT NULL CHECK (capacidad_maxima > 0),
    ocupacion_actual INT NOT NULL DEFAULT 0 CHECK (ocupacion_actual >= 0),
    estado VARCHAR(20) NOT NULL DEFAULT 'ACTIVA'
);

CREATE TABLE IF NOT EXISTS guias (
    id_guia SERIAL PRIMARY KEY,
    codigo_rastreo VARCHAR(40) UNIQUE NOT NULL,
    id_bodega_origen INT REFERENCES bodegas(id_bodega),
    id_bodega_destino INT REFERENCES bodegas(id_bodega),
    id_transportista INT NOT NULL,
    peso_kg NUMERIC(10,2) NOT NULL CHECK (peso_kg > 0),
    volumen_m3 NUMERIC(10,3) NOT NULL CHECK (volumen_m3 > 0),
    estado_actual VARCHAR(20) NOT NULL DEFAULT 'CREADA'
        CHECK (estado_actual IN ('CREADA', 'EN_BODEGA', 'EN_RUTA', 'ENTREGADO', 'DEVUELTO')),
    fecha_creacion TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_entrega_estimada TIMESTAMP,
    fecha_entrega_real TIMESTAMP
);

CREATE TABLE IF NOT EXISTS historial_estados (
    id_historial SERIAL PRIMARY KEY,
    id_guia INT NOT NULL REFERENCES guias(id_guia),
    estado_anterior VARCHAR(20),
    estado_nuevo VARCHAR(20) NOT NULL,
    observacion TEXT,
    usuario_bd VARCHAR(60) NOT NULL DEFAULT CURRENT_USER,
    fecha_cambio TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- =============================================================================
-- Vista UI de consolidación
-- =============================================================================

CREATE OR REPLACE VIEW vw_resumen_bodegas_guias AS
SELECT
    b.id_bodega,
    b.nombre,
    b.ciudad,
    b.capacidad_maxima,
    b.ocupacion_actual,
    ROUND(
        CASE
            WHEN b.capacidad_maxima > 0
            THEN (b.ocupacion_actual::NUMERIC / b.capacidad_maxima::NUMERIC) * 100
            ELSE 0
        END,
        2
    ) AS porcentaje_ocupacion,
    b.estado,
    COUNT(g.id_guia) AS total_guias,
    COUNT(g.id_guia) FILTER (WHERE g.estado_actual = 'CREADA') AS guias_creadas,
    COUNT(g.id_guia) FILTER (WHERE g.estado_actual = 'EN_BODEGA') AS guias_en_bodega,
    COUNT(g.id_guia) FILTER (WHERE g.estado_actual = 'EN_RUTA') AS guias_en_ruta,
    COUNT(g.id_guia) FILTER (WHERE g.estado_actual = 'ENTREGADO') AS guias_entregadas,
    COUNT(g.id_guia) FILTER (WHERE g.estado_actual = 'DEVUELTO') AS guias_devueltas
FROM bodegas b
LEFT JOIN guias g ON g.id_bodega_origen = b.id_bodega
GROUP BY b.id_bodega, b.nombre, b.ciudad, b.capacidad_maxima, b.ocupacion_actual, b.estado
ORDER BY b.id_bodega;

-- =============================================================================
-- Privilegios RBAC (principio de mínimo privilegio)
-- =============================================================================

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO rol_app_escritura;
GRANT SELECT, INSERT, UPDATE ON bodegas, guias TO rol_app_escritura;
GRANT SELECT, INSERT ON historial_estados TO rol_app_escritura;

-- Garantía de inmutabilidad en trazabilidad y prohibición de borrados
REVOKE UPDATE, DELETE ON historial_estados FROM rol_app_escritura, PUBLIC;
REVOKE DELETE ON bodegas, guias FROM rol_app_escritura, PUBLIC;

-- Auditor: solo lectura exclusiva sobre vistas e historial
GRANT SELECT ON vw_resumen_bodegas_guias, historial_estados TO rol_auditor_lectura;
GRANT SELECT ON vw_resumen_bodegas_guias TO rol_app_escritura;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON ALL TABLES IN SCHEMA public FROM rol_auditor_lectura;

-- DBA: control total sobre tablas y secuencias
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO rol_admin_dba;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO rol_admin_dba;

-- Configura contraseñas técnicas desde el entorno de Docker durante el primer arranque.
\getenv app_db_password APP_DB_PASSWORD
\getenv auditor_db_password AUDITOR_DB_PASSWORD
\if :{?app_db_password}
ALTER ROLE usr_ms_envios PASSWORD :'app_db_password';
\endif
\if :{?auditor_db_password}
ALTER ROLE usr_auditor PASSWORD :'auditor_db_password';
\endif
