BEGIN;

-- La ocupacion de las bodegas ya forma parte del respaldo.
ALTER TABLE public.guias DISABLE TRIGGER trg_control_aforo_bodega;

--
-- PostgreSQL database dump
--

\restrict Q6ZpjBpQ9IKBMtfraKtyIC0jJkTZ7ZniDOyRQ7llBH1En96qNXSptvS89BJqhOZ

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

INSERT INTO public.bodegas (id_bodega, nombre, ciudad, capacidad_maxima, ocupacion_actual, estado) VALUES (1, 'Bodega Norte', 'Barranquilla', 50, 1, 'ACTIVA') ON CONFLICT DO NOTHING;
INSERT INTO public.bodegas (id_bodega, nombre, ciudad, capacidad_maxima, ocupacion_actual, estado) VALUES (2, 'Bodega Centro', 'Barranquilla', 2, 2, 'ACTIVA') ON CONFLICT DO NOTHING;
INSERT INTO public.bodegas (id_bodega, nombre, ciudad, capacidad_maxima, ocupacion_actual, estado) VALUES (4, 'Bodega Miramar', 'Barranquilla', 2, 2, 'ACTIVA') ON CONFLICT DO NOTHING;
INSERT INTO public.bodegas (id_bodega, nombre, ciudad, capacidad_maxima, ocupacion_actual, estado) VALUES (3, 'Bodega Sur', 'Barranquilla', 10, 2, 'ACTIVA') ON CONFLICT DO NOTHING;


--
-- Data for Name: guias; Type: TABLE DATA; Schema: public; Owner: dba_admin
--

INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (2, 'TRK-002', 1, 1, 10, 3.00, 0.020, 'EN_RUTA', '2026-11-28 14:13:32.569281', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (1, 'TRK-001', 1, 1, 10, 5.50, 0.040, 'ENTREGADO', '2026-11-28 14:13:32.569281', NULL, '2026-11-28 14:13:32.59912') ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (3, 'TRK-003', 1, 1, 10, 2.00, 0.010, 'ENTREGADO', '2026-11-28 14:13:32.583774', NULL, '2026-11-28 14:50:29.663814') ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (7, 'TRK-15', 4, NULL, 11, 4.30, 0.050, 'ENTREGADO', '2026-11-28 14:51:59.870769', NULL, '2026-11-28 14:59:00.371995') ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (9, 'TRK-25', 4, NULL, 4, 4.30, 0.050, 'ENTREGADO', '2026-11-28 14:52:08.656505', NULL, '2026-11-28 14:59:11.887406') ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (6, 'TRK-13', 1, NULL, 4, 4.30, 0.050, 'DEVUELTO', '2026-11-28 14:51:49.492231', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (4, 'TRK-103', 3, NULL, 9, 4.30, 0.050, 'EN_RUTA', '2026-11-28 14:49:15.373217', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (5, 'TRK-10', 1, NULL, 1, 4.30, 0.050, 'EN_RUTA', '2026-11-28 14:51:46.2664', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (8, 'TRK-17', 1, NULL, 1, 4.30, 0.050, 'EN_RUTA', '2026-11-28 14:52:03.259973', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (13, 'TRK-2069', 1, 4, 1, 6.00, 0.050, 'ENTREGADO', '2026-11-28 17:11:03.625102', NULL, '2026-11-28 17:11:18.746192') ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (12, 'TRK-NEX-231', 3, 4, 3, 15.00, 2.050, 'ENTREGADO', '2026-11-28 17:10:20.24505', NULL, '2026-11-28 17:13:27.599574') ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (11, 'TRK-2032', 1, 1, 1, 4.50, 0.030, 'ENTREGADO', '2026-11-28 16:44:07.676818', NULL, '2026-11-28 17:13:33.36773') ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (16, 'TRK-6', 1, 4, 10, 6.00, 0.050, 'EN_RUTA', '2026-11-28 17:15:16.193794', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (15, 'TRK-2', 1, 1, 10, 6.00, 0.050, 'EN_RUTA', '2026-11-28 17:14:58.873317', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (14, 'TRK-1', 1, 2, 10, 6.00, 0.050, 'EN_RUTA', '2026-11-28 17:14:55.396271', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (25, 'TKR-0069', 3, NULL, 15, 5.00, 0.040, 'EN_BODEGA', '2026-11-29 01:25:40.883513', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (21, 'TKR-0145', 4, NULL, 12, 5.00, 0.040, 'EN_BODEGA', '2026-11-29 01:25:01.991035', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (20, 'TKR-0129', 4, NULL, 13, 5.00, 0.040, 'EN_BODEGA', '2026-11-29 01:24:54.493582', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (19, 'TKR-2453', 2, NULL, 1, 5.00, 0.040, 'EN_BODEGA', '2026-11-29 01:24:32.318031', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (18, 'TKR-2356', 2, NULL, 9, 5.00, 0.040, 'EN_BODEGA', '2026-11-29 01:24:19.692837', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (17, 'TKR-2342', 3, NULL, 2, 5.00, 0.040, 'EN_BODEGA', '2026-11-29 01:24:10.980669', NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.guias (id_guia, codigo_rastreo, id_bodega_origen, id_bodega_destino, id_transportista, peso_kg, volumen_m3, estado_actual, fecha_creacion, fecha_entrega_estimada, fecha_entrega_real) VALUES (26, 'TKR-0234', 3, NULL, 1, 59.00, 10.000, 'EN_RUTA', '2026-11-29 01:25:57.264507', NULL, NULL) ON CONFLICT DO NOTHING;


--
-- Data for Name: historial_estados; Type: TABLE DATA; Schema: public; Owner: dba_admin
--

INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (1, 1, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'dba_admin', '2026-11-28 14:13:32.5867') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (2, 2, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'dba_admin', '2026-11-28 14:13:32.5867') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (3, 3, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'dba_admin', '2026-11-28 14:13:32.5867') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (4, 1, 'EN_RUTA', 'ENTREGADO', 'Cambio validado por trigger', 'dba_admin', '2026-11-28 14:13:32.59912') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (5, 4, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:49:15.373217') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (6, 4, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:49:30.604156') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (7, 4, 'EN_RUTA', 'DEVUELTO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:49:48.345248') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (8, 4, 'DEVUELTO', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:49:57.6025') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (9, 3, 'EN_RUTA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:50:04.141413') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (10, 3, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:50:09.396031') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (11, 3, 'EN_RUTA', 'DEVUELTO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:50:27.389181') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (12, 3, 'DEVUELTO', 'ENTREGADO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:50:29.663814') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (13, 5, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:51:46.2664') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (14, 6, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:51:49.492231') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (15, 7, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:51:59.870769') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (16, 8, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:52:03.259973') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (17, 9, NULL, 'EN_BODEGA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 14:52:08.656505') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (18, 9, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:52:36.066976') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (19, 7, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:58:40.664795') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (20, 7, 'EN_RUTA', 'ENTREGADO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:59:00.371995') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (21, 9, 'EN_RUTA', 'ENTREGADO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:59:11.887406') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (22, 6, 'EN_BODEGA', 'DEVUELTO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 14:59:16.628437') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (23, 11, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 16:44:07.676818') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (24, 11, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 16:44:39.485952') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (25, 5, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:04:00.536198') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (26, 8, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:04:00.536198') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (27, 11, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:04:00.536198') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (28, 12, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 17:10:20.24505') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (29, 13, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 17:11:03.625102') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (30, 13, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:11:11.367219') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (31, 12, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:11:14.474267') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (32, 13, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:11:14.055627') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (33, 13, 'EN_RUTA', 'ENTREGADO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:11:18.746192') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (34, 12, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:11:58.82538') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (35, 12, 'EN_RUTA', 'DEVUELTO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:12:01.972992') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (36, 12, 'DEVUELTO', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:13:23.716674') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (37, 12, 'EN_RUTA', 'DEVUELTO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:13:25.886625') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (38, 12, 'DEVUELTO', 'ENTREGADO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:13:27.599574') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (39, 11, 'EN_RUTA', 'ENTREGADO', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:13:33.36773') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (40, 14, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 17:14:55.396271') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (41, 15, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 17:14:58.873317') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (42, 16, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-28 17:15:16.193794') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (43, 16, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:15:22.927616') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (44, 15, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:15:22.153084') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (45, 14, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-28 17:15:23.792076') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (46, 16, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:03:44.495634') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (47, 15, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:03:44.495634') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (48, 14, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:03:44.495634') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (49, 17, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-29 01:24:10.980669') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (50, 18, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-29 01:24:19.692837') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (51, 19, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-29 01:24:32.318031') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (52, 20, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-29 01:24:54.493582') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (53, 21, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-29 01:25:01.991035') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (54, 25, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-29 01:25:40.883513') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (55, 26, NULL, 'CREADA', 'Creacion inicial de guia', 'usr_ms_envios', '2026-11-29 01:25:57.264507') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (56, 25, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:26:24.208492') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (57, 21, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:26:25.008331') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (58, 20, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:26:25.833826') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (59, 19, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:26:26.669865') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (60, 18, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:26:27.348871') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (61, 17, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:26:28.054556') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (62, 26, 'CREADA', 'EN_BODEGA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:27:32.446604') ON CONFLICT DO NOTHING;
INSERT INTO public.historial_estados (id_historial, id_guia, estado_anterior, estado_nuevo, observacion, usuario_bd, fecha_cambio) VALUES (63, 26, 'EN_BODEGA', 'EN_RUTA', 'Cambio validado por trigger', 'usr_ms_envios', '2026-11-29 01:27:48.1021') ON CONFLICT DO NOTHING;


--
-- Name: bodegas_id_bodega_seq; Type: SEQUENCE SET; Schema: public; Owner: dba_admin
--

SELECT pg_catalog.setval('public.bodegas_id_bodega_seq', 5, true);


--
-- Name: guias_id_guia_seq; Type: SEQUENCE SET; Schema: public; Owner: dba_admin
--

SELECT pg_catalog.setval('public.guias_id_guia_seq', 26, true);


--
-- Name: historial_estados_id_historial_seq; Type: SEQUENCE SET; Schema: public; Owner: dba_admin
--

SELECT pg_catalog.setval('public.historial_estados_id_historial_seq', 63, true);


--
-- PostgreSQL database dump complete
--

\unrestrict Q6ZpjBpQ9IKBMtfraKtyIC0jJkTZ7ZniDOyRQ7llBH1En96qNXSptvS89BJqhOZ


ALTER TABLE public.guias ENABLE TRIGGER trg_control_aforo_bodega;
COMMIT;
