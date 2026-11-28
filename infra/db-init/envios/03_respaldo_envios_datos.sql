--
-- PostgreSQL database dump
--

BEGIN;

-- La ocupacion de las bodegas ya forma parte del respaldo.
ALTER TABLE public.guias DISABLE TRIGGER trg_control_aforo_bodega;

\restrict qxh7aKnlceJqVtZHYI9MSLalCWTJC0oRVZ9X4ZOdQrJwpw8eVKzD3Lcr8Pdx45j

-- Dumped from database version 16.16
-- Dumped by pg_dump version 16.16

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Data for Name: bodegas; Type: TABLE DATA; Schema: public; Owner: dba_admin
--

INSERT INTO public.bodegas (id_bodega, nombre, ciudad, capacidad_maxima, ocupacion_actual, estado) VALUES (2, 'Bodega Centro', 'Barranquilla', 2, 0, 'ACTIVA');
INSERT INTO public.bodegas (id_bodega, nombre, ciudad, capacidad_maxima, ocupacion_actual, estado) VALUES (3, 'Bodega Sur', 'Barranquilla', 10, 0, 'ACTIVA');
INSERT INTO public.bodegas (id_bodega, nombre, ciudad, capacidad_maxima, ocupacion_actual, estado) VALUES (1, 'Bodega Norte', 'Barranquilla', 50, 3, 'ACTIVA');
INSERT INTO public.bodegas (id_bodega, nombre, ciudad, capacidad_maxima, ocupacion_actual, estado) VALUES (4, 'Bodega Miramar', 'Barranquilla', 2, 0, 'ACTIVA');


--
-- Data for Name: guias; Type: TABLE DATA; Schema: public; Owner: dba_admin
--

INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (2, 'TRK-002', 1, 1, 10, 3.00, 0.020, 'EN_RUTA', '2026-11-28 14:13:32.569281', NULL, NULL);
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (1, 'TRK-001', 1, 1, 10, 5.50, 0.040, 'ENTREGADO', '2026-11-28 14:13:32.569281', NULL, '2026-11-28 14:13:32.59912');
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (4, 'TRK-103', 3, NULL, 9, 4.30, 0.050, 'EN_RUTA', '2026-11-28 14:49:15.373217', NULL, NULL);
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (3, 'TRK-003', 1, 1, 10, 2.00, 0.010, 'ENTREGADO', '2026-11-28 14:13:32.583774', NULL, '2026-11-28 14:50:29.663814');
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (5, 'TRK-10', 1, NULL, 4, 4.30, 0.050, 'EN_BODEGA', '2026-11-28 14:51:46.2664', NULL, NULL);
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (8, 'TRK-17', 1, NULL, 4, 4.30, 0.050, 'EN_BODEGA', '2026-11-28 14:52:03.259973', NULL, NULL);
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (7, 'TRK-15', 4, NULL, 11, 4.30, 0.050, 'ENTREGADO', '2026-11-28 14:51:59.870769', NULL, '2026-11-28 14:59:00.371995');
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (9, 'TRK-25', 4, NULL, 4, 4.30, 0.050, 'ENTREGADO', '2026-11-28 14:52:08.656505', NULL, '2026-11-28 14:59:11.887406');
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (6, 'TRK-13', 1, NULL, 4, 4.30, 0.050, 'DEVUELTO', '2026-11-28 14:51:49.492231', NULL, NULL);


--
-- Data for Name: historial_estados; Type: TABLE DATA; Schema: public; Owner: dba_admin
--

INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (1, 1, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'dba_admin', '2026-11-28 14:13:32.5867');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (2, 2, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'dba_admin', '2026-11-28 14:13:32.5867');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (3, 3, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'dba_admin', '2026-11-28 14:13:32.5867');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (4, 1, 'EN_RUTA', 'ENTREGADO', 'Cambio validado por trigger', 'dba_admin', '2026-11-28 14:13:32.59912');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (5, 4, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:49:15.373217');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (6, 4, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:49:30.604156');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (7, 4, 'EN_RUTA', 'DEVUELTO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:49:48.345248');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (8, 4, 'DEVUELTO', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:49:57.6025');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (9, 3, 'EN_RUTA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:50:04.141413');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (10, 3, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:50:09.396031');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (11, 3, 'EN_RUTA', 'DEVUELTO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:50:27.389181');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (12, 3, 'DEVUELTO', 'ENTREGADO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:50:29.663814');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (13, 5, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:51:46.2664');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (14, 6, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:51:49.492231');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (15, 7, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:51:59.870769');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (16, 8, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:52:03.259973');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (17, 9, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:52:08.656505');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (18, 9, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:52:36.066976');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (19, 7, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:58:40.664795');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (20, 7, 'EN_RUTA', 'ENTREGADO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:59:00.371995');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (21, 9, 'EN_RUTA', 'ENTREGADO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:59:11.887406');
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (22, 6, 'EN_BODEGA', 'DEVUELTO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:59:16.628437');


--
-- Name: bodegas_id_bodega_seq; Type: SEQUENCE SET; Schema: public; Owner: dba_admin
--

SELECT pg_catalog.setval('public.bodegas_id_bodega_seq', 5, true);


--
-- Name: guias_id_guia_seq; Type: SEQUENCE SET; Schema: public; Owner: dba_admin
--

SELECT pg_catalog.setval('public.guias_id_guia_seq', 10, true);


--
-- Name: historial_estados_id_historial_seq; Type: SEQUENCE SET; Schema: public; Owner: dba_admin
--

SELECT pg_catalog.setval('public.historial_estados_id_historial_seq', 22, true);


--
-- PostgreSQL database dump complete
--

\unrestrict qxh7aKnlceJqVtZHYI9MSLalCWTJC0oRVZ9X4ZOdQrJwpw8eVKzD3Lcr8Pdx45j


ALTER TABLE public.guias ENABLE TRIGGER trg_control_aforo_bodega;
COMMIT;
