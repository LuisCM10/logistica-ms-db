BEGIN;
ALTER TABLE guias ADD COLUMN IF NOT EXISTS express boolean NOT NULL DEFAULT false;
-- Reconstruir aforo a partir de las guías físicas, no de los contadores del respaldo.
UPDATE bodegas b SET ocupacion_actual = (SELECT count(*) FROM guias g WHERE g.id_bodega_origen=b.id_bodega AND g.estado_actual IN ('CREADA','EN_BODEGA'));
DO $$ BEGIN
 IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='ck_aforo_maximo' AND conrelid='bodegas'::regclass) THEN
  ALTER TABLE bodegas ADD CONSTRAINT ck_aforo_maximo CHECK (ocupacion_actual <= capacidad_maxima);
 END IF;
END $$;
CREATE OR REPLACE FUNCTION fn_control_aforo_bodega() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE anterior int; siguiente int;
BEGIN
 IF TG_OP <> 'INSERT' THEN
  IF OLD.estado_actual IN ('CREADA','EN_BODEGA') THEN anterior := OLD.id_bodega_origen; END IF;
 END IF;
 IF TG_OP <> 'DELETE' THEN
  IF NEW.estado_actual IN ('CREADA','EN_BODEGA') THEN siguiente := NEW.id_bodega_origen; END IF;
 END IF;
 IF anterior IS DISTINCT FROM siguiente THEN
  PERFORM 1 FROM bodegas WHERE id_bodega IN (anterior,siguiente) ORDER BY id_bodega FOR UPDATE;
  IF anterior IS NOT NULL THEN UPDATE bodegas SET ocupacion_actual=ocupacion_actual-1 WHERE id_bodega=anterior; END IF;
  IF siguiente IS NOT NULL THEN
   UPDATE bodegas SET ocupacion_actual=ocupacion_actual+1 WHERE id_bodega=siguiente AND ocupacion_actual<capacidad_maxima AND estado='ACTIVA';
   IF NOT FOUND THEN RAISE EXCEPTION 'Bodega % sin capacidad o inactiva', siguiente; END IF;
  END IF;
 END IF;
 RETURN NULL;
END $$;
DROP TRIGGER IF EXISTS trg_control_aforo_bodega ON guias;
CREATE TRIGGER trg_control_aforo_bodega AFTER INSERT OR UPDATE OR DELETE ON guias FOR EACH ROW EXECUTE FUNCTION fn_control_aforo_bodega();
CREATE OR REPLACE FUNCTION fn_validar_estado_guia() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  IF NEW.estado_actual NOT IN ('CREADA','EN_BODEGA') OR NEW.id_bodega_origen IS NULL OR NEW.id_bodega_destino IS NULL OR NEW.fecha_entrega_estimada IS NULL THEN
   RAISE EXCEPTION 'La guía inicial requiere origen, destino, fecha estimada y estado CREADA o EN_BODEGA';
  END IF;
 ELSE
  IF OLD.estado_actual IN ('ENTREGADO','DEVUELTO') AND NEW IS DISTINCT FROM OLD THEN
   IF NOT (OLD.estado_actual='ENTREGADO' AND OLD.id_bodega_destino IS NULL AND NEW.id_bodega_destino IS NOT NULL AND (to_jsonb(NEW)-'id_bodega_destino')=(to_jsonb(OLD)-'id_bodega_destino')) THEN RAISE EXCEPTION 'Guía en estado terminal'; END IF;
  END IF;
  IF OLD.estado_actual IS DISTINCT FROM NEW.estado_actual THEN
   IF NOT ((OLD.estado_actual='CREADA' AND NEW.estado_actual IN ('EN_BODEGA','DEVUELTO')) OR (OLD.estado_actual='EN_BODEGA' AND NEW.estado_actual IN ('EN_RUTA','DEVUELTO')) OR (OLD.estado_actual='EN_RUTA' AND NEW.estado_actual IN ('ENTREGADO','DEVUELTO','EN_BODEGA'))) THEN RAISE EXCEPTION 'Transición inválida: % -> %', OLD.estado_actual, NEW.estado_actual; END IF;
   IF NEW.estado_actual='ENTREGADO' THEN
    IF NEW.id_bodega_destino IS NULL THEN RAISE EXCEPTION 'Se requiere destino para entregar'; END IF;
    NEW.fecha_entrega_real := COALESCE(NEW.fecha_entrega_real, CURRENT_TIMESTAMP);
   END IF;
   INSERT INTO historial_estados(id_guia,estado_anterior,estado_nuevo,observacion) VALUES(NEW.id_guia,OLD.estado_actual,NEW.estado_actual,'Cambio validado por trigger');
  END IF;
 END IF;
 IF NEW.estado_actual <> 'ENTREGADO' AND NEW.fecha_entrega_real IS NOT NULL THEN RAISE EXCEPTION 'Fecha real solo para entrega'; END IF;
 IF NEW.fecha_entrega_real < NEW.fecha_creacion OR NEW.fecha_entrega_estimada < NEW.fecha_creacion THEN RAISE EXCEPTION 'Fecha anterior a la creación'; END IF;
 RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_validar_estado_guia ON guias;
CREATE TRIGGER trg_validar_estado_guia BEFORE INSERT OR UPDATE ON guias FOR EACH ROW EXECUTE FUNCTION fn_validar_estado_guia();
CREATE OR REPLACE FUNCTION fn_historial_inicial() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN INSERT INTO historial_estados(id_guia,estado_nuevo,observacion) VALUES(NEW.id_guia,NEW.estado_actual,'Creación inicial de guía'); RETURN NEW; END $$;
DROP TRIGGER IF EXISTS trg_historial_inicial ON guias;
CREATE TRIGGER trg_historial_inicial AFTER INSERT ON guias FOR EACH ROW EXECUTE FUNCTION fn_historial_inicial();
CREATE OR REPLACE FUNCTION fn_porcentaje_cumplimiento(p_id_transportista INT) RETURNS NUMERIC(5,2) LANGUAGE sql AS $$
 SELECT COALESCE(ROUND(100.0 * count(*) FILTER (WHERE fecha_entrega_real<=fecha_entrega_estimada)/NULLIF(count(*),0),2),0)::numeric(5,2)
 FROM guias WHERE id_transportista=p_id_transportista AND estado_actual='ENTREGADO' AND fecha_entrega_estimada IS NOT NULL AND fecha_entrega_real IS NOT NULL;
$$;
CREATE OR REPLACE PROCEDURE sp_despachar_lote_bodega(IN p_id_bodega int, IN p_id_transportista int) LANGUAGE plpgsql AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM bodegas WHERE id_bodega=p_id_bodega) THEN RAISE EXCEPTION 'Bodega inexistente'; END IF;
 UPDATE guias SET estado_actual='EN_RUTA' WHERE id_bodega_origen=p_id_bodega AND id_transportista=p_id_transportista AND estado_actual='EN_BODEGA';
 IF NOT FOUND THEN RAISE EXCEPTION 'No hay guías en bodega asignadas al transportista'; END IF;
END $$;
CREATE TABLE IF NOT EXISTS entregas_pendientes (id_guia int PRIMARY KEY REFERENCES guias(id_guia), sincronizada boolean NOT NULL DEFAULT false, error text, actualizado timestamp NOT NULL DEFAULT now());
CREATE OR REPLACE FUNCTION fn_encolar_entrega() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN IF NEW.estado_actual='ENTREGADO' AND (OLD.estado_actual IS DISTINCT FROM NEW.estado_actual OR (OLD.id_bodega_destino IS NULL AND NEW.id_bodega_destino IS NOT NULL)) THEN INSERT INTO entregas_pendientes(id_guia) VALUES(NEW.id_guia) ON CONFLICT DO NOTHING; END IF; RETURN NEW; END $$;
DROP TRIGGER IF EXISTS trg_encolar_entrega ON guias;
CREATE TRIGGER trg_encolar_entrega AFTER UPDATE ON guias FOR EACH ROW EXECUTE FUNCTION fn_encolar_entrega();
GRANT SELECT,INSERT,UPDATE ON entregas_pendientes TO rol_app_escritura;
GRANT SELECT ON bodegas,guias,entregas_pendientes TO rol_auditor_lectura;
GRANT ALL ON entregas_pendientes TO rol_admin_dba;
REVOKE ALL ON FUNCTION fn_porcentaje_cumplimiento(INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_despachar_lote_bodega(INT,INT) FROM PUBLIC;
COMMIT;
