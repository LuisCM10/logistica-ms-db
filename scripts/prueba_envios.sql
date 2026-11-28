-- 1. Crear bodega con capacidad pequeña (ej. 2) para probar aforo rápido
INSERT INTO bodegas (nombre, ciudad, capacidad_maxima)
VALUES ('Bodega Centro', 'Barranquilla', 2)
RETURNING *;

-- 2. Insertar 2 guías en bodega 1 (debe funcionar; ocupación pasa a 2)
INSERT INTO guias (codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual)
VALUES
  ('TRK-001', 1, 1, 10, 5.5, 0.04, 'EN_BODEGA'),
  ('TRK-002', 1, 1, 10, 3.0, 0.02, 'EN_BODEGA');

-- 3. Intentar insertar una 3ra guía (debe fallar por trg_control_aforo_bodega)
INSERT INTO guias (codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual)
VALUES ('TRK-003', 1, 1, 10, 2.0, 0.01, 'EN_BODEGA');

-- 4. Despachar lote en bodega 1 (pasa TRK-001 y TRK-002 a EN_RUTA y libera cupo)
CALL sp_despachar_lote_bodega(1, 10);

-- 5. Intentar transición inválida desde EN_RUTA a CREADA (debe fallar por trg_validar_estado_guia)
UPDATE guias SET estado_actual = 'CREADA' WHERE codigo_rastreo = 'TRK-001';

-- 6. Entregar guía y consultar cumplimiento del transportista 10
UPDATE guias SET estado_actual = 'ENTREGADO' WHERE codigo_rastreo = 'TRK-001';
SELECT fn_porcentaje_cumplimiento(10);
SELECT * FROM historial_estados ORDER BY id_historial DESC;