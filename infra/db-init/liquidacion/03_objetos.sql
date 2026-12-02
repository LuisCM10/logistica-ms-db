-- =============================================================================
-- db-liquidacion: Objetos Programables (Función, Procedimiento y Trigger)
-- Integrante 4 - Dominio Tarifas y Finanzas
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Función de cálculo de flete con peso físico vs. peso volumétrico
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_calcular_flete(
    p_origen VARCHAR,
    p_destino VARCHAR,
    p_peso_kg NUMERIC,
    p_volumen_m3 NUMERIC
)
RETURNS NUMERIC(12,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_peso_volumetrico NUMERIC(12,4);
    v_peso_cobrable NUMERIC(12,4);
    v_tarifa_base NUMERIC(12,2);
    v_costo_por_kg NUMERIC(10,2);
    v_costo_total NUMERIC(12,2);
BEGIN
    IF p_peso_kg IS NULL OR p_peso_kg <= 0 THEN
        RAISE EXCEPTION 'El peso físico (peso_kg) debe ser mayor a 0.';
    END IF;

    IF p_volumen_m3 IS NULL OR p_volumen_m3 < 0 THEN
        RAISE EXCEPTION 'El volumen (volumen_m3) no puede ser negativo.';
    END IF;

    v_peso_volumetrico := p_volumen_m3 * 250;
    v_peso_cobrable := GREATEST(p_peso_kg, v_peso_volumetrico);

    SELECT tarifa_base, costo_por_kg
    INTO v_tarifa_base, v_costo_por_kg
    FROM tarifas_zona
    WHERE LOWER(TRIM(origen_ciudad)) = LOWER(TRIM(p_origen))
      AND LOWER(TRIM(destino_ciudad)) = LOWER(TRIM(p_destino));

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe tarifa configurada para la ruta % -> %.', p_origen, p_destino;
    END IF;

    v_costo_total := ROUND((v_tarifa_base + (v_peso_cobrable * v_costo_por_kg))::NUMERIC, 2);
    RETURN v_costo_total;
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. Procedimiento transaccional de cierre / corte de liquidación
-- -----------------------------------------------------------------------------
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

    -- Bloquea únicamente las órdenes PENDIENTE (excluye automáticamente RETENIDO y LIQUIDADO)
    PERFORM 1
    FROM ordenes_pago_envio
    WHERE id_transportista = p_id_transportista
      AND estado_pago = 'PENDIENTE'
    FOR UPDATE;

    SELECT
        COUNT(*),
        COALESCE(SUM(valor_flete + monto_bono), 0.00)::NUMERIC(12,2),
        COALESCE(SUM(monto_multa), 0.00)::NUMERIC(12,2)
    INTO v_cantidad, v_total_bruto, v_total_descuentos
    FROM ordenes_pago_envio
    WHERE id_transportista = p_id_transportista
      AND estado_pago = 'PENDIENTE';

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
    WHERE id_transportista = p_id_transportista
      AND estado_pago = 'PENDIENTE';
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. Trigger de protección de liquidaciones en estado PAGADA
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_proteger_liquidacion_pagada()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.estado = 'PAGADA' THEN
        RAISE EXCEPTION 'La liquidacion #% se encuentra PAGADA y no admite modificaciones.', OLD.id_liquidacion;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_proteger_liquidacion_pagada ON liquidaciones;
CREATE TRIGGER trg_proteger_liquidacion_pagada
BEFORE UPDATE ON liquidaciones
FOR EACH ROW
EXECUTE FUNCTION fn_proteger_liquidacion_pagada();

-- -----------------------------------------------------------------------------
-- Privilegios RBAC sobre objetos programables
-- -----------------------------------------------------------------------------
REVOKE ALL ON FUNCTION fn_calcular_flete(VARCHAR, VARCHAR, NUMERIC, NUMERIC) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION fn_calcular_flete(VARCHAR, VARCHAR, NUMERIC, NUMERIC)
    TO rol_app_escritura, rol_auditor_lectura, rol_admin_dba;

REVOKE ALL ON PROCEDURE sp_generar_liquidacion(INT, DATE) FROM PUBLIC;
GRANT EXECUTE ON PROCEDURE sp_generar_liquidacion(INT, DATE)
    TO rol_app_escritura, rol_admin_dba;

REVOKE ALL ON FUNCTION fn_proteger_liquidacion_pagada() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION fn_proteger_liquidacion_pagada()
    TO rol_app_escritura, rol_admin_dba;
