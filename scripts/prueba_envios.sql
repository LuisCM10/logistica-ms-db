\set ON_ERROR_STOP on
BEGIN;
DO $$
DECLARE b int; a int; c int; pref text := 'TEST-'||txid_current()||'-';
BEGIN
 INSERT INTO bodegas(nombre,ciudad,capacidad_maxima) VALUES('Prueba transaccional','Barranquilla',2) RETURNING id_bodega INTO b;
 INSERT INTO guias(codigo_rastreo,id_bodega_origen,id_bodega_destino,id_transportista,peso_kg,volumen_m3,estado_actual,fecha_entrega_estimada)
 VALUES(pref||'A',b,b,1,1,0.004,'EN_BODEGA',now()+interval '1 day') RETURNING id_guia INTO a;
 INSERT INTO guias(codigo_rastreo,id_bodega_origen,id_bodega_destino,id_transportista,peso_kg,volumen_m3,estado_actual,fecha_entrega_estimada)
 VALUES(pref||'B',b,b,1,1,0.004,'EN_BODEGA',now()+interval '1 day') RETURNING id_guia INTO c;
 BEGIN
 INSERT INTO guias(codigo_rastreo,id_bodega_origen,id_bodega_destino,id_transportista,peso_kg,volumen_m3,estado_actual,fecha_entrega_estimada)
 VALUES(pref||'C',b,b,1,1,0.004,'EN_BODEGA',now()+interval '1 day');
 RAISE EXCEPTION 'TEST FAIL: aceptó sobreaforo' USING ERRCODE='XX000';
 EXCEPTION WHEN raise_exception THEN IF SQLERRM NOT LIKE 'Bodega % sin capacidad%' THEN RAISE; END IF; END;
 UPDATE guias SET estado_actual='DEVUELTO' WHERE id_guia=a;
 IF (SELECT ocupacion_actual FROM bodegas WHERE id_bodega=b)<>1 THEN RAISE EXCEPTION 'No libera devolución'; END IF;
 CALL sp_despachar_lote_bodega(b,1);
 IF (SELECT ocupacion_actual FROM bodegas WHERE id_bodega=b)<>0 THEN RAISE EXCEPTION 'No libera despacho'; END IF;
 UPDATE guias SET estado_actual='EN_BODEGA' WHERE id_guia=c;
 IF (SELECT ocupacion_actual FROM bodegas WHERE id_bodega=b)<>1 THEN RAISE EXCEPTION 'No reserva retorno'; END IF;
 UPDATE guias SET estado_actual='EN_RUTA' WHERE id_guia=c;
 UPDATE guias SET estado_actual='ENTREGADO' WHERE id_guia=c;
 IF NOT EXISTS (SELECT 1 FROM entregas_pendientes WHERE id_guia=c AND NOT sincronizada) THEN RAISE EXCEPTION 'No encola entrega'; END IF;
 BEGIN
 UPDATE guias SET estado_actual='EN_RUTA' WHERE id_guia=a;
 RAISE EXCEPTION 'TEST FAIL: reabrió devuelta' USING ERRCODE='XX000';
 EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'Guía en estado terminal' THEN RAISE; END IF; END;
 RAISE NOTICE 'PASS: aforo, devolución, retorno, estados y evento de entrega';
END $$;
ROLLBACK;
