-- =============================================================================
-- db-liquidacion: Esquema Relacional, Restricciones, Vista UI y Permisos RBAC
-- =============================================================================

CREATE TABLE IF NOT EXISTS transportistas (
    id_transportista SERIAL PRIMARY KEY,
    nombre VARCHAR(120) NOT NULL,
    documento VARCHAR(30) UNIQUE NOT NULL,
    calificacion NUMERIC(3,2) NOT NULL DEFAULT 5.00
        CHECK (calificacion >= 0 AND calificacion <= 5),
    activo BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS tarifas_zona (
    id_tarifa SERIAL PRIMARY KEY,
    origen_ciudad VARCHAR(80) NOT NULL,
    destino_ciudad VARCHAR(80) NOT NULL,
    tarifa_base NUMERIC(12,2) NOT NULL CHECK (tarifa_base >= 0),
    costo_por_kg NUMERIC(10,2) NOT NULL CHECK (costo_por_kg > 0),
    recargo_express NUMERIC(10,2) NOT NULL DEFAULT 0.00 CHECK (recargo_express >= 0),
    CONSTRAINT uq_tarifas_zona_ruta UNIQUE (origen_ciudad, destino_ciudad)
);

CREATE TABLE IF NOT EXISTS liquidaciones (
    id_liquidacion SERIAL PRIMARY KEY,
    id_transportista INT NOT NULL REFERENCES transportistas(id_transportista),
    fecha_corte DATE NOT NULL,
    total_bruto NUMERIC(12,2) NOT NULL DEFAULT 0.00 CHECK (total_bruto >= 0),
    total_descuentos NUMERIC(12,2) NOT NULL DEFAULT 0.00 CHECK (total_descuentos >= 0),
    total_neto NUMERIC(12,2) NOT NULL DEFAULT 0.00 CHECK (total_neto >= 0),
    estado VARCHAR(20) NOT NULL DEFAULT 'BORRADOR'
        CHECK (estado IN ('BORRADOR', 'APROBADA', 'PAGADA'))
);

CREATE TABLE IF NOT EXISTS ordenes_pago_envio (
    id_orden SERIAL PRIMARY KEY,
    codigo_rastreo VARCHAR(40) UNIQUE NOT NULL,
    id_transportista INT NOT NULL REFERENCES transportistas(id_transportista),
    valor_flete NUMERIC(12,2) NOT NULL CHECK (valor_flete > 0),
    monto_multa NUMERIC(12,2) NOT NULL DEFAULT 0.00 CHECK (monto_multa >= 0),
    monto_bono NUMERIC(12,2) NOT NULL DEFAULT 0.00 CHECK (monto_bono >= 0),
    estado_pago VARCHAR(20) NOT NULL DEFAULT 'PENDIENTE'
        CHECK (estado_pago IN ('PENDIENTE', 'LIQUIDADO', 'RETENIDO')),
    id_liquidacion INT NULL REFERENCES liquidaciones(id_liquidacion)
);

CREATE INDEX IF NOT EXISTS idx_ordenes_transportista
    ON ordenes_pago_envio (id_transportista);
CREATE INDEX IF NOT EXISTS idx_ordenes_estado_pago
    ON ordenes_pago_envio (estado_pago);
CREATE INDEX IF NOT EXISTS idx_liquidaciones_transportista
    ON liquidaciones (id_transportista);

-- =============================================================================
-- Vista UI: Estado de cuenta consolidado por transportista
-- =============================================================================

CREATE OR REPLACE VIEW vw_estado_cuenta_transportista AS
SELECT
    t.id_transportista,
    t.nombre,
    t.documento,
    t.calificacion,
    t.activo,
    COUNT(o.id_orden) AS total_ordenes,
    COUNT(o.id_orden) FILTER (WHERE o.estado_pago = 'PENDIENTE') AS ordenes_pendientes,
    COALESCE(
        SUM(o.valor_flete + o.monto_bono - o.monto_multa)
        FILTER (WHERE o.estado_pago = 'PENDIENTE'),
        0.00
    )::NUMERIC(12,2) AS saldo_pendiente,
    COUNT(o.id_orden) FILTER (WHERE o.estado_pago = 'RETENIDO') AS ordenes_retenidas,
    COALESCE(
        SUM(o.valor_flete + o.monto_bono - o.monto_multa)
        FILTER (WHERE o.estado_pago = 'RETENIDO'),
        0.00
    )::NUMERIC(12,2) AS saldo_retenido,
    COUNT(o.id_orden) FILTER (WHERE o.estado_pago = 'LIQUIDADO') AS ordenes_liquidadas,
    COALESCE(
        SUM(o.valor_flete + o.monto_bono - o.monto_multa)
        FILTER (WHERE o.estado_pago = 'LIQUIDADO'),
        0.00
    )::NUMERIC(12,2) AS saldo_total_liquidado
FROM transportistas t
LEFT JOIN ordenes_pago_envio o ON o.id_transportista = t.id_transportista
GROUP BY t.id_transportista, t.nombre, t.documento, t.calificacion, t.activo
ORDER BY t.id_transportista;

-- =============================================================================
-- Privilegios RBAC (principio de mínimo privilegio)
-- =============================================================================

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO rol_app_escritura;
GRANT SELECT, INSERT, UPDATE ON transportistas, tarifas_zona, ordenes_pago_envio, liquidaciones TO rol_app_escritura;
REVOKE DELETE ON transportistas, tarifas_zona, ordenes_pago_envio, liquidaciones FROM rol_app_escritura, PUBLIC;

GRANT SELECT ON vw_estado_cuenta_transportista TO rol_app_escritura, rol_auditor_lectura;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON ALL TABLES IN SCHEMA public FROM rol_auditor_lectura;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO rol_admin_dba;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO rol_admin_dba;
