GRANT SELECT ON incidencias, tipos_incidencia TO rol_auditor_lectura;
CREATE OR REPLACE FUNCTION fn_validar_incidencia() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF OLD.estado='RESUELTA' AND NEW IS DISTINCT FROM OLD THEN RAISE EXCEPTION 'Incidencia resuelta inmutable'; END IF;
 IF NEW.estado IS DISTINCT FROM OLD.estado AND NOT ((OLD.estado='ABIERTA' AND NEW.estado IN ('EN_REVISION','RESUELTA')) OR (OLD.estado='EN_REVISION' AND NEW.estado='RESUELTA')) THEN RAISE EXCEPTION 'Transición de incidencia inválida'; END IF;
 IF ROW(NEW.codigo_rastreo,NEW.id_transportista,NEW.id_tipo) IS DISTINCT FROM ROW(OLD.codigo_rastreo,OLD.id_transportista,OLD.id_tipo) THEN RAISE EXCEPTION 'Identificación de incidencia inmutable'; END IF;
 IF NEW.estado='RESUELTA' THEN NEW.fecha_resolucion=COALESCE(NEW.fecha_resolucion,now()); END IF;
 RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_validar_incidencia ON incidencias;
CREATE TRIGGER trg_validar_incidencia BEFORE UPDATE ON incidencias FOR EACH ROW EXECUTE FUNCTION fn_validar_incidencia();
