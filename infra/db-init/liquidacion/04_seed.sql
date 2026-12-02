BEGIN;
INSERT INTO transportistas(id_transportista,nombre,documento)
SELECT n,'Transportista Demo '||n,'DEMO-T'||n FROM unnest(ARRAY[1,2,3,4,9,10,11,12,13,15]) n ON CONFLICT DO NOTHING;
SELECT setval(pg_get_serial_sequence('transportistas','id_transportista'),GREATEST((SELECT max(id_transportista) FROM transportistas),(SELECT last_value FROM transportistas_id_transportista_seq)),true);
INSERT INTO tarifas_zona(origen_ciudad,destino_ciudad,tarifa_base,costo_por_kg) VALUES ('Barranquilla','Barranquilla',10000,2000) ON CONFLICT DO NOTHING;
-- Solo guías entregadas con ruta conocida en el respaldo o semilla de Envíos.
INSERT INTO ordenes_pago_envio(codigo_rastreo,id_transportista,valor_flete,monto_multa,estado_pago)
VALUES ('TRK-001',10,30000,0,'PENDIENTE'),('TRK-003',10,15000,0,'PENDIENTE'),
 ('TRK-2069',1,35000,0,'PENDIENTE'),('TRK-NEX-231',3,1035000,0,'PENDIENTE'),
 ('TRK-2032',1,25000,0,'PENDIENTE'),('GUIA-1010',1,22500,4500,'RETENIDO')
ON CONFLICT(codigo_rastreo) DO NOTHING;
COMMIT;
