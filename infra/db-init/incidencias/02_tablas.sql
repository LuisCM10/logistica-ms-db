-- =============================================================================
-- db-incidencias: Esquema Relacional, Bitácora Inmutable, Vista UI y RBAC
-- =============================================================================

CREATE TABLE IF NOT EXISTS tipos_incidencia (
    id_tipo SERIAL PRIMARY KEY,
    nombre VARCHAR(40) UNIQUE NOT NULL
        CHECK (nombre IN ('RETRASO', 'DANO_PARCIAL', 'PERDIDA', 'DIRECCION_ERRONEA')),
    porcentaje_penalizacion NUMERIC(5,2) NOT NULL DEFAULT 0.00
        CHECK (porcentaje_penalizacion >= 0 AND porcentaje_penalizacion <= 100),
    requiere_bloqueo_pago BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE IF NOT EXISTS incidencias (
    id_incidencia SERIAL PRIMARY KEY,
    codigo_rastreo VARCHAR(40) NOT NULL,
    id_transportista INT NOT NULL CHECK (id_transportista > 0),
    id_tipo INT NOT NULL REFERENCES tipos_incidencia(id_tipo),
    descripcion TEXT NOT NULL,
    estado VARCHAR(20) NOT NULL DEFAULT 'ABIERTA'
        CHECK (estado IN ('ABIERTA', 'EN_REVISION', 'RESUELTA')),
    fecha_reporte TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_resolucion TIMESTAMP NULL
);

CREATE TABLE IF NOT EXISTS auditoria_incidencias (
    id_audit SERIAL PRIMARY KEY,
    id_incidencia INT NOT NULL REFERENCES incidencias(id_incidencia),
    accion VARCHAR(30) NOT NULL,
    detalle TEXT,
    usuario_bd VARCHAR(60) NOT NULL DEFAULT CURRENT_USER,
    fecha_evento TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_incidencias_codigo_rastreo
    ON incidencias (codigo_rastreo);
CREATE INDEX IF NOT EXISTS idx_incidencias_estado
    ON incidencias (estado);
CREATE INDEX IF NOT EXISTS idx_auditoria_incidencia
    ON auditoria_incidencias (id_incidencia);
CREATE INDEX IF NOT EXISTS idx_auditoria_fecha_evento
    ON auditoria_incidencias (fecha_evento DESC);

-- =============================================================================
-- Vista UI: Bitácora de auditoría para el panel de solo lectura
-- =============================================================================

CREATE OR REPLACE VIEW vw_bitacora_auditoria AS
SELECT
    a.id_audit,
    a.id_incidencia,
    i.codigo_rastreo,
    i.id_transportista,
    t.nombre AS tipo_incidencia,
    i.estado AS estado_incidencia,
    a.accion,
    a.detalle,
    a.usuario_bd,
    a.fecha_evento
FROM auditoria_incidencias a
LEFT JOIN incidencias i ON i.id_incidencia = a.id_incidencia
LEFT JOIN tipos_incidencia t ON t.id_tipo = i.id_tipo
ORDER BY a.fecha_evento DESC, a.id_audit DESC;

-- =============================================================================
-- Privilegios RBAC (principio de mínimo privilegio)
-- =============================================================================

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO rol_app_escritura;
GRANT SELECT, INSERT, UPDATE ON tipos_incidencia, incidencias TO rol_app_escritura;
GRANT SELECT, INSERT ON auditoria_incidencias TO rol_app_escritura;

-- Garantía de inmutabilidad en la bitácora y prohibición de borrados
REVOKE UPDATE, DELETE ON auditoria_incidencias FROM rol_app_escritura, PUBLIC;
REVOKE DELETE ON tipos_incidencia, incidencias FROM rol_app_escritura, PUBLIC;

-- Auditor: solo lectura exclusiva sobre vista y bitácora de auditoría
GRANT SELECT ON vw_bitacora_auditoria, auditoria_incidencias TO rol_app_escritura, rol_auditor_lectura;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON ALL TABLES IN SCHEMA public FROM rol_auditor_lectura;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO rol_admin_dba;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO rol_admin_dba;
