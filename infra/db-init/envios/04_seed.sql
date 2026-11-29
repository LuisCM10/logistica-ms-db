-- Datos adicionales de demostración; conserva el respaldo 03.
BEGIN;
INSERT INTO bodegas (nombre, ciudad, capacidad_maxima)
SELECT 'Bodega Demo Integrante 5', 'Barranquilla', 10
WHERE NOT EXISTS (SELECT 1 FROM bodegas WHERE nombre = 'Bodega Demo Integrante 5');

WITH datos AS (
    SELECT n, 'GUIA-' || (1000 + n)::text AS codigo,
           1 + ((n - 1) % 3) AS transportista
    FROM generate_series(1, 10) AS g(n)
), nuevas AS (
    INSERT INTO guias (codigo_rastreo, id_bodega_origen, id_bodega_destino,
                       id_transportista, peso_kg, volumen_m3, estado_actual,
                       fecha_entrega_estimada, fecha_entrega_real)
    SELECT d.codigo, b.id_bodega, b.id_bodega, d.transportista, 2.5, 0.025,
           CASE WHEN d.n = 10 THEN 'ENTREGADO' WHEN d.n = 1 THEN 'CREADA' ELSE 'EN_BODEGA' END,
           NOW() + INTERVAL '1 day', CASE WHEN d.n = 10 THEN NOW() END
    FROM datos d CROSS JOIN (
        SELECT id_bodega FROM bodegas WHERE nombre = 'Bodega Demo Integrante 5' ORDER BY id_bodega LIMIT 1
    ) b
    WHERE NOT EXISTS (SELECT 1 FROM guias g WHERE g.codigo_rastreo = d.codigo)
    RETURNING id_guia, estado_actual
)
INSERT INTO historial_estados (id_guia, estado_nuevo, observacion)
SELECT id_guia, estado_actual, 'Datos semilla de demostración' FROM nuevas;
COMMIT;
