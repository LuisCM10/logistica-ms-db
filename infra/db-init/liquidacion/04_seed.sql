BEGIN;
INSERT INTO transportistas (id_transportista, nombre, documento)
VALUES (1, 'Transportista Demo 1', 'DEMO-T1'),
       (2, 'Transportista Demo 2', 'DEMO-T2'),
       (3, 'Transportista Demo 3', 'DEMO-T3')
ON CONFLICT DO NOTHING;
SELECT setval(pg_get_serial_sequence('transportistas','id_transportista'),
              GREATEST((SELECT MAX(id_transportista) FROM transportistas),
                       (SELECT last_value FROM transportistas_id_transportista_seq)), true);

INSERT INTO tarifas_zona (origen_ciudad, destino_ciudad, tarifa_base, costo_por_kg)
VALUES ('Barranquilla', 'Barranquilla', 10000, 2000)
ON CONFLICT (origen_ciudad, destino_ciudad) DO NOTHING;

INSERT INTO ordenes_pago_envio (codigo_rastreo, id_transportista, valor_flete, estado_pago)
SELECT 'GUIA-' || (1000 + n)::text, 1 + ((n - 1) % 3), 15000,
       CASE WHEN n = 10 THEN 'RETENIDO' ELSE 'PENDIENTE' END
FROM generate_series(1, 10) AS g(n)
ON CONFLICT (codigo_rastreo) DO NOTHING;
COMMIT;
