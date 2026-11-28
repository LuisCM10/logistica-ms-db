DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_app_escritura') THEN
        CREATE ROLE rol_app_escritura;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_auditor_lectura') THEN
        CREATE ROLE rol_auditor_lectura;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'usr_ms_envios') THEN
        CREATE USER usr_ms_envios WITH PASSWORD 'pass_envios_2026';
    END IF;
END$$;

GRANT rol_app_escritura TO usr_ms_envios;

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

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO rol_app_escritura;
GRANT SELECT, INSERT, UPDATE ON bodegas, guias TO rol_app_escritura;
GRANT SELECT, INSERT ON historial_estados TO rol_app_escritura;
GRANT SELECT ON bodegas, guias, historial_estados TO rol_auditor_lectura;