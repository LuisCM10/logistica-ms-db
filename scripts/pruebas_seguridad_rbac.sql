-- =============================================================================
-- Pruebas de Seguridad RBAC e Inmutabilidad (Integrante 2 - DBA)
-- Compatible con psql y Adminer (sin metacomandos exclusivos de psql).
--
-- Ejecución desde PowerShell contra cada motor PostgreSQL:
--   Get-Content -Raw .\scripts\pruebas_seguridad_rbac.sql | docker exec -i db-envios psql -v ON_ERROR_STOP=1 -U dba_admin -d db_envios
--   Get-Content -Raw .\scripts\pruebas_seguridad_rbac.sql | docker exec -i db-liquidacion psql -v ON_ERROR_STOP=1 -U dba_admin -d db_liquidacion
--   Get-Content -Raw .\scripts\pruebas_seguridad_rbac.sql | docker exec -i db-incidencias psql -v ON_ERROR_STOP=1 -U dba_admin -d db_incidencias
-- =============================================================================

-- 1. Matriz de privilegios efectivos en la base de datos actual
SELECT
    current_database() AS base_datos,
    r.rolname AS usuario,
    t.table_name AS objeto,
    t.table_type AS tipo,
    has_table_privilege(r.rolname, format('%I.%I', t.table_schema, t.table_name), 'SELECT') AS puede_select,
    has_table_privilege(r.rolname, format('%I.%I', t.table_schema, t.table_name), 'INSERT') AS puede_insert,
    has_table_privilege(r.rolname, format('%I.%I', t.table_schema, t.table_name), 'UPDATE') AS puede_update,
    has_table_privilege(r.rolname, format('%I.%I', t.table_schema, t.table_name), 'DELETE') AS puede_delete
FROM pg_roles r
CROSS JOIN information_schema.tables t
WHERE t.table_schema = 'public'
  AND r.rolname IN ('usr_auditor', 'usr_ms_envios', 'usr_ms_liquidacion', 'usr_ms_incidencias')
ORDER BY r.rolname, t.table_type, t.table_name;

-- 2. Suite automatizada de pruebas de acceso y rechazo nativo (permission denied)
DO $$
DECLARE
    v_db TEXT := current_database();
BEGIN
    RAISE NOTICE '=== Iniciando pruebas RBAC en % ===', v_db;

    IF v_db = 'db_envios' THEN
        SET LOCAL ROLE usr_auditor;
        PERFORM 1 FROM vw_resumen_bodegas_guias LIMIT 1;
        PERFORM 1 FROM historial_estados LIMIT 1;
        RESET ROLE;
        RAISE NOTICE '[PASS] db_envios | usr_auditor SELECT en vista e historial permitido';

        BEGIN
            SET LOCAL ROLE usr_auditor;
            INSERT INTO bodegas (nombre, ciudad, capacidad_maxima)
            VALUES ('RBAC_TEST', 'Cali', 5);
            RAISE EXCEPTION '[FAIL] db_envios | usr_auditor pudo insertar en bodegas';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_envios | usr_auditor INSERT bodegas bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_auditor;
            DELETE FROM historial_estados WHERE id_historial = 1;
            RAISE EXCEPTION '[FAIL] db_envios | usr_auditor pudo borrar historial_estados';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_envios | usr_auditor DELETE historial_estados bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_ms_envios;
            DELETE FROM historial_estados WHERE id_historial = 1;
            RAISE EXCEPTION '[FAIL] db_envios | usr_ms_envios pudo borrar historial_estados';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_envios | usr_ms_envios DELETE historial_estados bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_ms_envios;
            UPDATE historial_estados SET observacion = 'intento_alteracion' WHERE id_historial = 1;
            RAISE EXCEPTION '[FAIL] db_envios | usr_ms_envios pudo actualizar historial_estados';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_envios | usr_ms_envios UPDATE historial_estados bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_ms_envios;
            DELETE FROM guias WHERE id_guia = 1;
            RAISE EXCEPTION '[FAIL] db_envios | usr_ms_envios pudo borrar guias';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_envios | usr_ms_envios DELETE guias bloqueado -> %', SQLERRM;
        END;

    ELSIF v_db = 'db_liquidacion' THEN
        SET LOCAL ROLE usr_auditor;
        PERFORM 1 FROM vw_estado_cuenta_transportista LIMIT 1;
        RESET ROLE;
        RAISE NOTICE '[PASS] db_liquidacion | usr_auditor SELECT en vw_estado_cuenta_transportista permitido';

        BEGIN
            SET LOCAL ROLE usr_auditor;
            INSERT INTO transportistas (nombre, documento)
            VALUES ('RBAC_TEST', 'DOC-RBAC-1');
            RAISE EXCEPTION '[FAIL] db_liquidacion | usr_auditor pudo insertar en transportistas';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_liquidacion | usr_auditor INSERT transportistas bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_auditor;
            DELETE FROM liquidaciones WHERE id_liquidacion = 1;
            RAISE EXCEPTION '[FAIL] db_liquidacion | usr_auditor pudo borrar liquidaciones';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_liquidacion | usr_auditor DELETE liquidaciones bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_ms_liquidacion;
            DELETE FROM ordenes_pago_envio WHERE id_orden = 1;
            RAISE EXCEPTION '[FAIL] db_liquidacion | usr_ms_liquidacion pudo borrar ordenes_pago_envio';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_liquidacion | usr_ms_liquidacion DELETE ordenes_pago_envio bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_ms_liquidacion;
            DELETE FROM liquidaciones WHERE id_liquidacion = 1;
            RAISE EXCEPTION '[FAIL] db_liquidacion | usr_ms_liquidacion pudo borrar liquidaciones';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_liquidacion | usr_ms_liquidacion DELETE liquidaciones bloqueado -> %', SQLERRM;
        END;

    ELSIF v_db = 'db_incidencias' THEN
        SET LOCAL ROLE usr_auditor;
        PERFORM 1 FROM vw_bitacora_auditoria LIMIT 1;
        PERFORM 1 FROM auditoria_incidencias LIMIT 1;
        RESET ROLE;
        RAISE NOTICE '[PASS] db_incidencias | usr_auditor SELECT en vw_bitacora_auditoria y bitacora permitido';

        BEGIN
            SET LOCAL ROLE usr_auditor;
            INSERT INTO incidencias (codigo_rastreo, id_transportista, id_tipo, descripcion)
            VALUES ('RBAC-1', 1, 1, 'test');
            RAISE EXCEPTION '[FAIL] db_incidencias | usr_auditor pudo insertar en incidencias';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_incidencias | usr_auditor INSERT incidencias bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_auditor;
            DELETE FROM auditoria_incidencias WHERE id_audit = 1;
            RAISE EXCEPTION '[FAIL] db_incidencias | usr_auditor pudo borrar auditoria_incidencias';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_incidencias | usr_auditor DELETE auditoria_incidencias bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_ms_incidencias;
            DELETE FROM auditoria_incidencias WHERE id_audit = 1;
            RAISE EXCEPTION '[FAIL] db_incidencias | usr_ms_incidencias pudo borrar auditoria_incidencias';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_incidencias | usr_ms_incidencias DELETE auditoria_incidencias bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_ms_incidencias;
            UPDATE auditoria_incidencias SET detalle = 'intento_alteracion' WHERE id_audit = 1;
            RAISE EXCEPTION '[FAIL] db_incidencias | usr_ms_incidencias pudo actualizar auditoria_incidencias';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_incidencias | usr_ms_incidencias UPDATE auditoria_incidencias bloqueado -> %', SQLERRM;
        END;

        BEGIN
            SET LOCAL ROLE usr_ms_incidencias;
            DELETE FROM incidencias WHERE id_incidencia = 1;
            RAISE EXCEPTION '[FAIL] db_incidencias | usr_ms_incidencias pudo borrar incidencias';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE '[PASS] db_incidencias | usr_ms_incidencias DELETE incidencias bloqueado -> %', SQLERRM;
        END;
    ELSE
        RAISE EXCEPTION 'Base de datos no reconocida para esta suite: %', v_db;
    END IF;

    RESET ROLE;
    RAISE NOTICE '=== Suite RBAC finalizada sin fallos en % ===', v_db;
END$$;

-- =============================================================================
-- 3. Bloques directos para demostración en vivo ante el jurado
--    (Copia y pega un bloque en Adminer/psql para mostrar el ERROR rojo nativo)
--
-- [db_envios]
--   SET ROLE usr_auditor;
--   DELETE FROM historial_estados WHERE id_historial = 1;
--   RESET ROLE;
--
-- [db_liquidacion]
--   SET ROLE usr_auditor;
--   INSERT INTO transportistas (nombre, documento) VALUES ('Demo', '000');
--   RESET ROLE;
--
-- [db_incidencias]
--   SET ROLE usr_auditor;
--   DELETE FROM auditoria_incidencias WHERE id_audit = 1;
--   RESET ROLE;
-- =============================================================================
