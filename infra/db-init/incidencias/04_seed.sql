-- Porcentajes ilustrativos para la demo; no son tarifas contractuales.
BEGIN;
INSERT INTO tipos_incidencia (nombre, porcentaje_penalizacion, requiere_bloqueo_pago)
VALUES ('RETRASO', 5, FALSE), ('DANO_PARCIAL', 20, TRUE),
       ('PERDIDA', 100, TRUE), ('DIRECCION_ERRONEA', 0, FALSE)
ON CONFLICT (nombre) DO NOTHING;

-- La orden GUIA-1010 se inicializa retenida en la BD de Liquidación.
-- No se llama una API desde los scripts de inicialización de PostgreSQL.
INSERT INTO incidencias (codigo_rastreo, id_transportista, id_tipo, descripcion)
SELECT 'GUIA-1010', 1, t.id_tipo, 'Demo: daño parcial reportado en la entrega'
FROM tipos_incidencia t WHERE t.nombre = 'DANO_PARCIAL'
AND NOT EXISTS (SELECT 1 FROM incidencias i WHERE i.codigo_rastreo = 'GUIA-1010'
    AND i.descripcion = 'Demo: daño parcial reportado en la entrega');
COMMIT;
