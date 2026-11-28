CREATE OR REPLACE FUNCTION fn_validar_estado_guia()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.estado_actual = OLD.estado_actual THEN
        RETURN NEW;
    END IF;

    IF OLD.estado_actual = 'ENTREGADO' THEN
        RAISE EXCEPTION 'No se puede cambiar el estado de una guia ya ENTREGADA (guia %)', OLD.codigo_rastreo;
    END IF;

    IF OLD.estado_actual = 'CREADA' AND NEW.estado_actual NOT IN ('EN_BODEGA', 'DEVUELTO') THEN
        RAISE EXCEPTION 'Transicion invalida de CREADA a %', NEW.estado_actual;
    ELSIF OLD.estado_actual = 'EN_BODEGA' AND NEW.estado_actual NOT IN ('EN_RUTA', 'DEVUELTO') THEN
        RAISE EXCEPTION 'Transicion invalida de EN_BODEGA a %', NEW.estado_actual;
    ELSIF OLD.estado_actual = 'EN_RUTA' AND NEW.estado_actual NOT IN ('ENTREGADO', 'DEVUELTO', 'EN_BODEGA') THEN
        RAISE EXCEPTION 'Transicion invalida de EN_RUTA a %', NEW.estado_actual;
    END IF;

    IF NEW.estado_actual = 'ENTREGADO' AND NEW.fecha_entrega_real IS NULL THEN
        NEW.fecha_entrega_real := CURRENT_TIMESTAMP;
    END IF;

    INSERT INTO historial_estados (id_guia, estado_anterior, estado_nuevo, observacion)
    VALUES (NEW.id_guia, OLD.estado_actual, NEW.estado_actual, 'Cambio validado por trigger');

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_validar_estado_guia ON guias;
CREATE TRIGGER trg_validar_estado_guia
BEFORE UPDATE ON guias
FOR EACH ROW
EXECUTE FUNCTION fn_validar_estado_guia();

CREATE OR REPLACE FUNCTION fn_control_aforo_bodega()
RETURNS TRIGGER AS $$
DECLARE
    v_cap INT;
    v_ocup INT;
BEGIN
    IF NEW.id_bodega_origen IS NOT NULL THEN
        SELECT capacidad_maxima, ocupacion_actual
        INTO v_cap, v_ocup
        FROM bodegas
        WHERE id_bodega = NEW.id_bodega_origen
        FOR UPDATE;

        IF TG_OP = 'INSERT' AND NEW.estado_actual IN ('CREADA', 'EN_BODEGA') THEN
            IF v_ocup + 1 > v_cap THEN
                RAISE EXCEPTION 'La bodega % excede su capacidad maxima (%/%).', NEW.id_bodega_origen, v_ocup + 1, v_cap;
            END IF;
            UPDATE bodegas SET ocupacion_actual = ocupacion_actual + 1 WHERE id_bodega = NEW.id_bodega_origen;
        ELSIF TG_OP = 'UPDATE' AND OLD.estado_actual IN ('CREADA', 'EN_BODEGA') AND NEW.estado_actual = 'EN_RUTA' THEN
            UPDATE bodegas
            SET ocupacion_actual = GREATEST(ocupacion_actual - 1, 0)
            WHERE id_bodega = NEW.id_bodega_origen;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_control_aforo_bodega ON guias;
CREATE TRIGGER trg_control_aforo_bodega
AFTER INSERT OR UPDATE ON guias
FOR EACH ROW
EXECUTE FUNCTION fn_control_aforo_bodega();

CREATE OR REPLACE FUNCTION fn_porcentaje_cumplimiento(p_id_transportista INT)
RETURNS NUMERIC(5,2) AS $$
DECLARE
    v_total INT;
    v_a_tiempo INT;
BEGIN
    SELECT COUNT(*) INTO v_total
    FROM guias
    WHERE id_transportista = p_id_transportista
      AND estado_actual = 'ENTREGADO';

    IF v_total = 0 THEN
        RETURN 0.00;
    END IF;

    SELECT COUNT(*) INTO v_a_tiempo
    FROM guias
    WHERE id_transportista = p_id_transportista
      AND estado_actual = 'ENTREGADO'
      AND fecha_entrega_real IS NOT NULL
      AND (fecha_entrega_estimada IS NULL OR fecha_entrega_real <= fecha_entrega_estimada);

    RETURN ROUND((v_a_tiempo::NUMERIC / v_total::NUMERIC) * 100, 2);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE PROCEDURE sp_despachar_lote_bodega(
    IN p_id_bodega INT,
    IN p_id_transportista INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM bodegas WHERE id_bodega = p_id_bodega) THEN
        RAISE EXCEPTION 'La bodega % no existe', p_id_bodega;
    END IF;

    UPDATE guias
    SET estado_actual = 'EN_RUTA',
        id_transportista = p_id_transportista
    WHERE id_bodega_origen = p_id_bodega
      AND estado_actual = 'EN_BODEGA';
END;
$$;

GRANT EXECUTE ON FUNCTION fn_porcentaje_cumplimiento(INT) TO rol_app_escritura, rol_auditor_lectura;
GRANT EXECUTE ON PROCEDURE sp_despachar_lote_bodega(INT, INT) TO rol_app_escritura;