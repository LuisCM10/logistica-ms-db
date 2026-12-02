BEGIN;
CREATE OR REPLACE FUNCTION fn_calcular_flete(p_origen varchar,p_destino varchar,p_peso numeric,p_volumen numeric,p_express boolean) RETURNS numeric LANGUAGE plpgsql AS $$
DECLARE base numeric; recargo numeric;
BEGIN
 base := fn_calcular_flete(p_origen,p_destino,p_peso,p_volumen);
 IF p_express THEN
  SELECT recargo_express INTO recargo FROM tarifas_zona WHERE lower(trim(origen_ciudad))=lower(trim(p_origen)) AND lower(trim(destino_ciudad))=lower(trim(p_destino));
  base := base+COALESCE(recargo,0);
 END IF;
 RETURN round(base,2);
END $$;
REVOKE ALL ON FUNCTION fn_calcular_flete(varchar,varchar,numeric,numeric,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION fn_calcular_flete(varchar,varchar,numeric,numeric,boolean) TO rol_app_escritura,rol_auditor_lectura,rol_admin_dba;
ALTER TABLE ordenes_pago_envio ADD COLUMN IF NOT EXISTS retencion_manual boolean NOT NULL DEFAULT false;
ALTER TABLE ordenes_pago_envio ADD COLUMN IF NOT EXISTS multa_incidencias numeric(12,2) NOT NULL DEFAULT 0;
CREATE TABLE IF NOT EXISTS incidencia_estado (
 codigo_rastreo varchar(40) PRIMARY KEY, token text NOT NULL, pendiente boolean NOT NULL DEFAULT true,
 bloqueada boolean NOT NULL DEFAULT false, porcentaje numeric(5,2) NOT NULL DEFAULT 0 CHECK(porcentaje BETWEEN 0 AND 100)
);
INSERT INTO incidencia_estado(codigo_rastreo,token,pendiente,bloqueada,porcentaje) VALUES ('GUIA-1010','seed',false,true,20) ON CONFLICT DO NOTHING;
UPDATE ordenes_pago_envio SET multa_incidencias=4500 WHERE codigo_rastreo='GUIA-1010' AND monto_multa=4500 AND multa_incidencias=0 AND estado_pago<>'LIQUIDADO';
GRANT SELECT,INSERT,UPDATE ON incidencia_estado TO rol_app_escritura;
GRANT SELECT(codigo_rastreo,pendiente,bloqueada,porcentaje) ON incidencia_estado TO rol_auditor_lectura;
GRANT ALL ON incidencia_estado TO rol_admin_dba;
GRANT SELECT ON transportistas,tarifas_zona,ordenes_pago_envio,liquidaciones TO rol_auditor_lectura;
CREATE UNIQUE INDEX IF NOT EXISTS uq_tarifa_normalizada ON tarifas_zona(lower(trim(origen_ciudad)),lower(trim(destino_ciudad)));
CREATE OR REPLACE FUNCTION fn_proteger_liquidacion_pagada() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF OLD.estado='PAGADA' AND NEW IS DISTINCT FROM OLD THEN RAISE EXCEPTION 'Liquidación pagada inmutable'; END IF;
 IF NEW.estado IS DISTINCT FROM OLD.estado AND NOT ((OLD.estado='BORRADOR' AND NEW.estado='APROBADA') OR (OLD.estado='APROBADA' AND NEW.estado='PAGADA')) THEN RAISE EXCEPTION 'Transición de liquidación inválida'; END IF;
 IF ROW(NEW.id_transportista,NEW.fecha_corte,NEW.total_bruto,NEW.total_descuentos,NEW.total_neto) IS DISTINCT FROM ROW(OLD.id_transportista,OLD.fecha_corte,OLD.total_bruto,OLD.total_descuentos,OLD.total_neto) THEN RAISE EXCEPTION 'Totales del corte inmutables'; END IF;
 RETURN NEW;
END $$;
CREATE OR REPLACE FUNCTION fn_proteger_orden_liquidada() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF OLD.estado_pago='LIQUIDADO' AND NEW IS DISTINCT FROM OLD THEN RAISE EXCEPTION 'Orden liquidada inmutable'; END IF;
 IF (NEW.estado_pago='LIQUIDADO') IS DISTINCT FROM (NEW.id_liquidacion IS NOT NULL) THEN RAISE EXCEPTION 'Estado y liquidación inconsistentes'; END IF;
 RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_proteger_orden_liquidada ON ordenes_pago_envio;
CREATE TRIGGER trg_proteger_orden_liquidada BEFORE UPDATE ON ordenes_pago_envio FOR EACH ROW EXECUTE FUNCTION fn_proteger_orden_liquidada();
CREATE OR REPLACE PROCEDURE sp_generar_liquidacion(
    IN p_id_transportista INT,
    IN p_fecha_corte DATE DEFAULT CURRENT_DATE
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_cantidad INT;
    v_total_bruto NUMERIC(12,2);
    v_total_descuentos NUMERIC(12,2);
    v_total_neto NUMERIC(12,2);
    v_id_liquidacion INT;
    v_ids INT[];
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM transportistas WHERE id_transportista = p_id_transportista
    ) THEN
        RAISE EXCEPTION 'El transportista #% no existe.', p_id_transportista;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM transportistas WHERE id_transportista = p_id_transportista AND activo = TRUE
    ) THEN
        RAISE EXCEPTION 'El transportista #% se encuentra inactivo.', p_id_transportista;
    END IF;

    PERFORM pg_advisory_xact_lock(p_id_transportista::bigint);
    -- Bloquea únicamente las órdenes PENDIENTE (excluye automáticamente RETENIDO y LIQUIDADO)
    SELECT array_agg(id_orden) INTO v_ids FROM (
      SELECT id_orden FROM ordenes_pago_envio WHERE id_transportista=p_id_transportista AND estado_pago='PENDIENTE' ORDER BY id_orden FOR UPDATE
    ) bloqueadas;

    SELECT
        COUNT(*),
        COALESCE(SUM(valor_flete + monto_bono), 0.00)::NUMERIC(12,2),
        COALESCE(SUM(monto_multa), 0.00)::NUMERIC(12,2)
    INTO v_cantidad, v_total_bruto, v_total_descuentos
    FROM ordenes_pago_envio
    WHERE id_orden = ANY(v_ids);

    IF v_cantidad = 0 THEN
        RAISE EXCEPTION 'No existen ordenes PENDIENTE para liquidar del transportista #% (las ordenes RETENIDO quedan excluidas).', p_id_transportista;
    END IF;

    v_total_neto := GREATEST(v_total_bruto - v_total_descuentos, 0.00);

    INSERT INTO liquidaciones (
        id_transportista,
        fecha_corte,
        total_bruto,
        total_descuentos,
        total_neto,
        estado
    )
    VALUES (
        p_id_transportista,
        COALESCE(p_fecha_corte, CURRENT_DATE),
        v_total_bruto,
        v_total_descuentos,
        v_total_neto,
        'BORRADOR'
    )
    RETURNING id_liquidacion INTO v_id_liquidacion;

    UPDATE ordenes_pago_envio
    SET estado_pago = 'LIQUIDADO',
        id_liquidacion = v_id_liquidacion
    WHERE id_orden = ANY(v_ids);
END;
$$;

COMMIT;
