# CargoPulse DB — Logística y envíos

Proyecto académico de Bases de Datos. Arquitectura Database per Service con PostgreSQL 16, FastAPI, React/Vite, Nginx y Docker Compose. Esta versión completa la integración operativa de Envíos, Liquidación, Incidencias y Auditoría y conserva el respaldo original de Envíos.

## 1. Instalación en Windows

1. Extrae el ZIP en una carpeta nueva. Abre Docker Desktop (motor Linux/WSL2) y la terminal PowerShell de VS Code en la raíz, donde se encuentra `docker-compose.yml`.
2. **Si ya tienes los contenedores originales activos**, abre primero la carpeta original y ejecuta `docker compose down` (sin `-v`). Esto detiene los contenedores y conserva sus volúmenes. No borres la carpeta ni los volúmenes originales.
3. En la carpeta nueva ejecuta:

```powershell
Copy-Item .env.example .env
$env:COMPOSE_BAKE="false"
docker compose up -d --build --wait --wait-timeout 180
docker compose ps
```

La plantilla define `COMPOSE_PROJECT_NAME=cargopulse-corregido`, creando volúmenes separados. Se esperan nueve servicios saludables. Si alguna compilación tarda más, consulta `docker compose ps` y `docker compose logs --tail 100 <servicio>`. En Bash usa `cp .env.example .env`.

Abre **http://localhost:3000**. Los datos semilla son ilustrativos. El Gateway se publica únicamente en localhost. No existe exposición directa de PostgreSQL ni de las API internas.

### Credenciales de la demostración

| Perfil | Contraseña inicial | Funciones |
|---|---|---|
| operador | `operador-demo-2026` | Envíos e Incidencias: escritura; Liquidación: lectura |
| liquidador | `liquidador-demo-2026` | Liquidación: escritura; Envíos e Incidencias: lectura |
| auditor | `auditor-demo-2026` | Lectura de módulos y simulación controlada de privilegios |

Para cambiar de perfil, selecciónalo en la barra superior e ingresa su contraseña. Las contraseñas se configuran en `.env` mediante `ROLE_*_PASSWORD`; permanecen en memoria del navegador mientras dura la sesión y no en localStorage. El backend verifica las credenciales en cada solicitud, y aplica las restricciones del perfil y las cuentas SQL correspondientes. Las credenciales de PostgreSQL son independientes: mantén los nombres técnicos de la plantilla (`usr_ms_envios`, `usr_ms_liquidacion`, `usr_ms_incidencias`, `usr_auditor`); las contraseñas técnicas se aplican al inicializar bases nuevas. Si cambias las contraseñas de una base ya creada, debes rotarlas también en PostgreSQL.

**Alcance de seguridad:** autenticación compartida por perfil, adecuada para la demostración local, no un sistema de identidades individuales para producción. Para producción se necesitan HTTPS, credenciales individuales, sesiones/tokens, limitación de intentos, secretos no predeterminados y endurecimiento adicional. Cambia también `INTERNAL_TOKEN` fuera de la demo. Los endpoints internos están protegidos por el token y no se publican por el Gateway.

## 2. Arquitectura

| Contenedor | Puerto interno | Responsabilidad |
|---|---:|---|
| api-gateway | 80 (host 3000) | Nginx, punto de entrada |
| frontend | 80 | React + Vite, servido en Nginx |
| ms-envios | 8001 | Bodegas, guías, aforo, historial y SLA |
| ms-liquidacion | 8000 | Transportistas, tarifas, órdenes, cortes |
| ms-incidencias | 8000 | Novedades, multas, retención, resolución |
| ms-auditoria | 8000 | Vistas, historial y diagnóstico RBAC |
| db-envios | 5432 | Volumen `vol_envios` |
| db-liquidacion | 5432 | Volumen `vol_liquidacion` |
| db-incidencias | 5432 | Volumen `vol_incidencias` |

```mermaid
flowchart TD
 U[Usuario] --> G[Nginx Gateway]
 G --> F[React Vite]
 G --> E[Envíos]
 G --> L[Liquidación]
 G --> I[Incidencias]
 G --> A[Auditoría]
 E --> DE[(db_envios)]
 L --> DL[(db_liquidacion)]
 I --> DI[(db_incidencias)]
 E -->|Entrega idempotente| L
 I -->|Validación guía| E
 I -->|Reserva y confirmación| L
 A --> DE
 A --> DL
 A --> DI
```

`red_backend_bd` es interna; `red_frontend` conecta Gateway y servicios. Cada microservicio operativo accede únicamente a su BD. Auditoría consulta las tres con cuentas restringidas. Las referencias entre dominios se validan por API, no por claves foráneas entre bases.

## 3. Modelo de datos y objetos SQL

| BD | Entidades y claves principales | Relaciones |
|---|---|---|
| Envíos | `bodegas(id_bodega)`, `guias(id_guia, codigo_rastreo UNIQUE)`, `historial_estados(id_historial)`, `entregas_pendientes(id_guia)` | Bodega 1:N guías origen y destino; guía 1:N historial; guía 1:0..1 evento de entrega |
| Liquidación | `transportistas(id_transportista)`, `tarifas_zona(id_tarifa, ruta única)`, `ordenes_pago_envio(id_orden, codigo_rastreo UNIQUE)`, `liquidaciones(id_liquidacion)`, `incidencia_estado(codigo_rastreo)` | Transportista 1:N órdenes y cortes; corte 1:N órdenes; estado de incidencias por código |
| Incidencias | `tipos_incidencia(id_tipo)`, `incidencias(id_incidencia)`, `auditoria_incidencias(id_audit)` | Tipo 1:N incidencias; incidencia 1:N eventos de auditoría |

### Envíos

- `fn_control_aforo_bodega` reserva o libera un cupo al cambiar la pertenencia física (CREADA/EN_BODEGA), contempla retorno, devolución, movimiento entre bodegas y capacidad concurrente mediante bloqueo de filas.
- `fn_validar_estado_guia`: CREADA → EN_BODEGA/DEVUELTO; EN_BODEGA → EN_RUTA/DEVUELTO; EN_RUTA → ENTREGADO/DEVUELTO/EN_BODEGA. Estados terminales inmutables, salvo completar el destino faltante de una entrega histórica.
- `fn_historial_inicial` y trigger de estados guardan trazabilidad también para SQL directo. `sp_despachar_lote_bodega` despacha únicamente guías asignadas al transportista seleccionado; no reasigna transportistas silenciosamente.
- `fn_porcentaje_cumplimiento` excluye entregas sin fechas verificables. El panel indica cuántas entregas fueron evaluadas.
- `fn_encolar_entrega` registra el evento en la misma transacción de la guía. Si el API financiero falla, permanece en `entregas_pendientes` y el operador puede reintentar.

### Liquidación

- Flete = tarifa base + máximo(peso físico, volumen × 250 kg/m³) × costo/kg + recargo fijo si el servicio es express. Tarifas únicas por ruta normalizada.
- Una entrega genera una sola orden, incluso si la respuesta HTTP se pierde o se repite. El alta manual en Liquidación es una recuperación de una guía entregada: no permite inventar importes ni códigos.
- `sp_generar_liquidacion` serializa cortes del mismo transportista, bloquea y utiliza exactamente el mismo conjunto de órdenes PENDIENTE. Excluye las RETENIDO. Fecha de corte es el identificador temporal del cierre; el corte toma las órdenes pendientes al ejecutarlo.
- Los cortes avanzan BORRADOR → APROBADA → PAGADA. Se protegen totales y órdenes ya liquidadas. El saldo neto del cierre no es negativo.

### Incidencias

| Tipo | Multa | Retención mientras abierta o en revisión |
|---|---:|---|
| RETRASO | 5% | No |
| DANO_PARCIAL | 20% | Sí |
| PERDIDA | 100% | Sí |
| DIRECCION_ERRONEA | 0% | No |

Política de demo: se acumulan porcentajes hasta 100% del flete; resolver conserva la multa aplicada y libera el bloqueo cuando no queden incidencias bloqueantes. Las retenciones manuales se mantienen separadas. No se permite registrar incidencias financieras sobre órdenes ya liquidadas. El historial de auditoría se registra por trigger y no puede ser modificado ni eliminado por los usuarios de aplicación.

### Consistencia entre bases

La integración utiliza transacciones locales, no una transacción distribuida. Incidencias reserva primero el estado financiero por código (retención provisional), guarda el cambio local y después confirma el resumen de bloqueos y penalizaciones. Si no se completa la confirmación, la orden queda retenida hasta usar **Reconciliar pago** en Incidencias. La reserva también existe antes de que se genere una orden. El token de reserva evita confirmaciones antiguas. Las entregas registradas con problemas de tarifa o comunicación se reintentan en Envíos. No se ocultan errores ni se afirma atomicidad entre las tres bases.

## 4. Demostración recomendada

1. Con Operador, crea bodega de capacidad 2, registra guía (origen, destino, transportista, fecha estimada), intenta superar aforo y verifica historial.
2. Despacha la guía (EN_RUTA). Registra una incidencia de daño parcial desde Incidencias. Puedes añadir una segunda incidencia bloqueante y pasar a revisión.
3. Entrega la guía. La orden se crea automáticamente en Liquidación y aparece retenida, con multa. El reintento no genera otra orden.
4. Resuelve la primera incidencia: la orden sigue retenida si hay otra bloqueante. Resuelve las restantes: la orden queda pendiente, con multas conservadas. Si hay sincronización pendiente, utiliza reconciliación.
5. Ingresa como Liquidador. Genera el corte del transportista y cambia BORRADOR → APROBADA → PAGADA. Comprueba que las órdenes retenidas se excluyen y las cerradas no cambian.
6. Ingresa como Auditor. Consulta historial, vistas y pruebas de permisos en Auditoría. Verifica que no puedes escribir en los módulos.

Los datos históricos con destino o fecha estimada faltante se conservan sin inventar información. Completa destino desde Envíos cuando se conozca realmente. Las guías entregadas históricas con destino conocido cuentan con órdenes semilla coherentes; las incompletas no se facturan hasta corregirlas. La tarifa inicial de Barranquilla a Barranquilla es de COP 10.000 + COP 2.000/kg. Crea rutas adicionales como Liquidador si se requieren.

## 5. Pruebas y validación

Pruebas de integración real desde la raíz. Dejan datos de prueba identificados `E2E-...`:

```powershell
python .\scripts\test_integracion.py
Get-Content -Raw .\scripts\prueba_envios.sql | docker compose exec -T db-envios psql -v ON_ERROR_STOP=1 -U dba_admin -d db_envios
Get-Content -Raw .\scripts\pruebas_seguridad_rbac.sql | docker compose exec -T db-envios psql -v ON_ERROR_STOP=1 -U dba_admin -d db_envios
Get-Content -Raw .\scripts\pruebas_seguridad_rbac.sql | docker compose exec -T db-liquidacion psql -v ON_ERROR_STOP=1 -U dba_admin -d db_liquidacion
Get-Content -Raw .\scripts\pruebas_seguridad_rbac.sql | docker compose exec -T db-incidencias psql -v ON_ERROR_STOP=1 -U dba_admin -d db_incidencias
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\test_persistencia.ps1
```

`test_persistencia.ps1` ejecuta la misma prueba integral con `--reiniciar`. Comprueba que los tres contenedores de PostgreSQL cambien de ID y compara la guía, la orden automática, el corte pagado y las dos incidencias resueltas antes y después de recrearlos. Usa `CARGOPULSE_URL` para indicar otro puerto local si has levantado un proyecto Compose aislado en ese puerto.

Para unitarias (sesiones SQL y llamadas HTTP simuladas): instala los requisitos del servicio en un entorno virtual y, desde cada carpeta `services/ms-envios`, `services/ms-incidencias`, `services/ms-liquidacion`, ejecuta `python -m unittest discover -s tests -v`. No requieren PostgreSQL real.

La revisión del PR #4 registró 20 pruebas unitarias exitosas entre Envíos, Incidencias y Liquidación.

El 1 de diciembre de 2026, el proyecto aislado en el puerto 3300 compiló con Vite y levantó los nueve servicios saludables. La guía `E2E-ABDA869A99` generó una sola orden al entregarse y al reintentar la sincronización. El flujo comprobó la retención con dos incidencias y la liberación al resolver la última. Tras recrear los tres contenedores de PostgreSQL se conservaron la guía `#37`, la orden `#7`, el corte pagado `#1` y las incidencias resueltas `#2` y `#3`.

La guía `E2E-F6BE5B852E` también verificó que Liquidador puede retener y liberar manualmente una orden sin incidencias bloqueantes antes de generar el corte.

## 6. API

Todas las operaciones públicas de negocio requieren las cabeceras `X-DB-Role` y `X-Role-Password`. Health y documentación son accesibles sin contraseña. Para usar Swagger, pulsa Authorize y configura Perfil (`X-DB-Role`) y ClavePerfil (`X-Role-Password`). También puedes usar un cliente HTTP.

| Prefijo | Endpoints principales (relativos al prefijo) |
|---|---|
| `/api/envios` | GET `/bodegas`, `/guias`, `/guias/{id}/historial`, `/transportistas/{id}/cumplimiento`; POST `/bodegas`, `/guias`, `/bodegas/{id}/despachar`, `/guias/{id}/sincronizar`; PATCH `/guias/{id}/estado` |
| `/api/liquidacion` | GET `/transportistas`, `/tarifas`, `/tarifas/cotizar`, `/ordenes`, `/estado-cuenta`, `/liquidaciones`; POST `/transportistas`, `/tarifas`, `/ordenes`, `/liquidaciones/generar`; PATCH `/ordenes/{codigo}/retener`, `/ordenes/{codigo}/liberar`, `/liquidaciones/{id}/estado` |
| `/api/incidencias` | GET `/tipos-incidencia`, `/incidencias`; POST `/incidencias`, `/reconciliar/{codigo}`; PATCH `/incidencias/{id}/revision`, `/incidencias/{id}/resolver` |
| `/api/auditoria` | GET `/auditoria` y diagnóstico de privilegios; operaciones de prueba controladas |

Documentación disponible en `http://localhost:3000/api/envios/docs`, `/api/liquidacion/docs`, `/api/incidencias/docs` y `/api/auditoria/docs`. Cada servicio tiene `/health`. En Windows, ejecuta `npm.cmd ci` y `npm.cmd run dev` dentro de `frontend/web` para usar Vite con el Gateway activo.

## 7. Persistencia y respaldos

`docker compose down` conserva volúmenes; `docker compose down -v` los elimina. Los scripts de `infra/db-init` **solo se ejecutan cuando el volumen es nuevo**. No uses `down -v` si tienes datos que necesitas. Esta entrega está diseñada para una instalación aislada y limpia; no modifica tu repositorio remoto ni migra automáticamente bases anteriores. Para preservar datos antiguos, exporta respaldos primero y realiza una migración revisada de los tres dominios; no copies únicamente un volumen de Envíos al esquema nuevo.

`scripts/actualizar_seed_envios.ps1` genera respaldos locales de las tres bases en `backups/`. El respaldo histórico `03_respaldo_envios_datos.sql` se conserva para instalaciones nuevas. Los archivos `05_integridad.sql` se aplican después de las semillas.

Para actualizar bases de una instalación anterior al PR #4, ensaya con copias de los volúmenes. Selecciona el proyecto Compose de las copias, deja PostgreSQL activo y detén los servicios que escriben antes de tomar los respaldos:

```powershell
docker compose stop ms-envios ms-liquidacion ms-incidencias
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\migrar_bd_existentes.ps1
```

El script valida y copia los tres respaldos a una carpeta temporal, luego ejecuta los cambios `05_integridad.sql` en una transacción por base. Antes de reactivar el uso operativo en una instalación migrada, revisa las guías históricas sin orden y concilia las incidencias y retenciones previas. Conserva el `.env` y el nombre de proyecto que corresponden a los datos que vas a actualizar.

### Resultado de la migración local del 1 de diciembre de 2026

La instalación del puerto 3000 conserva sus tres volúmenes originales, 20 guías, 11 órdenes, 2 incidencias y la trazabilidad de Envíos. Se verificaron tres respaldos antes de la migración y los nueve servicios quedaron saludables.

- Las nueve órdenes de la semilla `GUIA-1001` a `GUIA-1009` quedaron en retención manual porque sus guías aún no estaban entregadas. En el ensayo sobre la copia se comprobó que quedaron fuera del corte.
- Se conciliaron las incidencias abiertas de `GUIA-1010` y `PERSISTENCIA-3798f87a486a`. Cada orden conservó su ID, flete y estado `RETENIDO`. Se aplicó una multa de COP 3.000 por orden según el tipo de incidencia.
- Las guías `TRK-001` y `TRK-003` siguen sin orden porque su transportista histórico no figura en Liquidación. En `TRK-15` y `TRK-25` también falta el destino. Cualquier recuperación de esas órdenes requiere confirmar los datos con el equipo.
