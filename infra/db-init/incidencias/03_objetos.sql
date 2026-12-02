BEGIN;

CREATE OR REPLACE FUNCTION public.fn_auditoria_incidencia()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO public.auditoria_incidencias
            (id_incidencia, accion, detalle, usuario_bd, fecha_evento)
        VALUES (NEW.id_incidencia, TG_OP,
                'Creación: ' || NEW.estado, current_user, NOW());
    ELSIF OLD.estado IS DISTINCT FROM NEW.estado THEN
        INSERT INTO public.auditoria_incidencias
            (id_incidencia, accion, detalle, usuario_bd, fecha_evento)
        VALUES (NEW.id_incidencia, TG_OP,
                OLD.estado || ' -> ' || NEW.estado, current_user, NOW());
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_auditoria_incidencia ON public.incidencias;
CREATE TRIGGER trg_auditoria_incidencia
AFTER INSERT OR UPDATE ON public.incidencias
FOR EACH ROW EXECUTE FUNCTION public.fn_auditoria_incidencia();

REVOKE UPDATE, DELETE, TRUNCATE ON public.auditoria_incidencias
FROM rol_app_escritura, rol_auditor_lectura, PUBLIC;

COMMIT;
