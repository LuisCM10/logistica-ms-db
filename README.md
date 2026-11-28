# CargoPulse DB — Sistema de Logística y Envíos Basado en Microservicios

Proyecto final de Bases de Datos implementado bajo una arquitectura de **microservicios con bases de datos aisladas** (*Database per Service*), despliegue orquestado con **Docker Compose**, volúmenes persistentes, control de acceso basado en roles (**RBAC**) y reglas de negocio críticas ejecutadas directamente en **PostgreSQL 16** (Triggers, Funciones, Procedimientos Almacenados y Vistas).

---

## 1. Arquitectura del Sistema

El ecosistema divide la operación logística en tres dominios desacoplados:

| Servicio | Puerto Host | Base de Datos | Puerto interno BD | Responsabilidad Principal |
| :--- | :---: | :--- | :---: | :--- |
| **`api-gateway`** (Nginx) | `3000` | — | — | Punto de entrada para el panel y las API. |
| **`frontend`** (React + Vite en Nginx) | — | — | — | Panel operativo web para bodegas, guías, despacho masivo, historial y SLA. |
| **`ms-envios`** (FastAPI) | — | `db-envios` (`db_envios`) | `5432` | Gestión de bodegas, aforo, ciclo de vida de guías, despacho por lotes y cumplimiento SLA. |
| **`ms-liquidacion`** (pendiente) | — | `db-liquidacion` (`db_liquidacion`) | `5432` | Tarifación por peso/volumen, órdenes de pago y cierres de liquidación. |
| **`ms-incidencias`** (pendiente) | — | `db-incidencias` (`db_incidencias`) | `5432` | Registro de novedades, bloqueos operativos, reclamos y resolución. |

### Redes y contrato de integración

Las tres bases están en `red_backend_bd`, una red interna sin puertos PostgreSQL publicados en el host. Los volúmenes nombrados guardan los datos y los directorios de inicialización se montan en solo lectura. El frontend y el Gateway pertenecen a `red_frontend`. Envíos usa ambas redes y llega a PostgreSQL por el nombre de servicio `db-envios`.

El Gateway publica el puerto `3000` y dirige `/` al frontend. En una llamada como `/api/envios/bodegas`, Nginx reenvía `/bodegas` a `ms-envios:8001`. Las rutas `/api/liquidacion/` y `/api/incidencias/` apuntan a sus futuros servicios en el puerto interno `8000` y devuelven HTTP `503` mientras esos servicios no estén disponibles.

Para incorporar Liquidación e Incidencias cuando llegue su código:

- Usar los nombres de servicio `ms-liquidacion` y `ms-incidencias`, conectarlos a ambas redes y declarar una dependencia `service_healthy` sobre su propia base.
- Inyectar `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` y `DB_PASSWORD`. Cada microservicio recibe la cuenta de aplicación de su dominio. Los perfiles y privilegios de esas cuentas se coordinan con el responsable de PostgreSQL.
- Exponer `GET /health` con una consulta `SELECT 1` a la base propia y devolver `{"status":"ok","service":"<nombre>"}` cuando responda correctamente.
- Proponer `8000` dentro de los nuevos contenedores y dirigir las llamadas por nombre de servicio. Envíos sigue en `8001` durante la transición. Tras acordar el puerto de Liquidación, configurar `LIQUIDACION_URL` en `.env`. El valor predeterminado actual es `http://ms-liquidacion:8002`.

### Estructura del Repositorio

```text
logistica-ms-db/
├── docker-compose.yml              # Orquestación de contenedores, redes y volúmenes persistentes
├── .env.example                    # Plantilla de variables de entorno
├── README.md                       # Guía de instalación, arquitectura y pruebas
├── frontend/
│   ├── Dockerfile                  # Compilación de Vite y servicio estático con Nginx
│   ├── web/                        # Aplicación React y cliente API
│   ├── index.html                  # Panel HTML de referencia
│   └── envios-demo.html             # Demo HTML de referencia
├── infra/
│   ├── db-init/
│   │   ├── envios/                 # Scripts de inicialización de db-envios (roles, tablas, triggers, SP, seed)
│   │   ├── liquidacion/            # Scripts de inicialización de db-liquidacion
│   │   └── incidencias/            # Scripts de inicialización de db-incidencias
│   └── nginx/
│       ├── default.conf            # Rutas del API Gateway
│       └── frontend.conf           # Servidor web estático del panel
├── scripts/
│   ├── prueba_envios.sql           # Pruebas SQL directas de triggers, funciones y SP
│   ├── test_persistencia.ps1        # Prueba de persistencia de Envíos por el Gateway
│   └── actualizar_seed_envios.ps1  # Exportación/restauración de datos semilla con sincronización de secuencias
└── services/
    └── ms-envios/                  # Microservicio FastAPI conectado con usuario restringido usr_ms_envios
```

---

## 2. Requisitos Previos

* **Git**
* **Docker Desktop** (con motor Linux/WSL2 activo en Windows)
* **PowerShell** o terminal **Bash**

---

## 3. Puesta en Marcha Paso a Paso (En Cualquier Computador)

### Paso 1: Clonar el repositorio
```bash
git clone https://github.com/LuisCM10/logistica-ms-db
cd logistica-ms-db
```

### Paso 2: Configurar las variables de entorno
Crea tu archivo `.env` local a partir de la plantilla (el archivo `.env` está ignorado en Git por seguridad):

* **Windows (PowerShell):**
  ```powershell
  Copy-Item .env.example .env
  ```
* **Linux / macOS / Git Bash:**
  ```bash
  cp .env.example .env
  ```

### Paso 3: Iniciar Docker Desktop y levantar los servicios
Asegúrate de que **Docker Desktop** esté abierto y muestre *Engine running*. Luego levanta las bases de datos, Envíos, el frontend y el Gateway.

* **Windows (PowerShell):**
  ```powershell
  $env:COMPOSE_BAKE="false"
  docker compose up -d --build --wait
  ```
* **Linux / macOS:**
  ```bash
  docker compose up -d --build --wait
  ```

### Paso 4: Verificar el estado de los contenedores
```bash
docker compose ps
```
Confirma que los seis servicios aparezcan como `healthy`. PostgreSQL comprueba que el servidor acepta conexiones TCP. Envíos comprueba su conexión con la base a través de `/health`. El frontend comprueba que Nginx sirve la página inicial y el Gateway comprueba que puede responder a su propio `/health`.

Para consultar PostgreSQL desde la terminal del host, ejecuta `psql` dentro del servicio. Este ejemplo usa la cuenta y la base de la plantilla:

```powershell
docker compose exec -T db-envios psql -U dba_admin -d db_envios -c 'SELECT current_database();'
```

### Paso 5: Acceder a la aplicación y documentación API
* **Interfaz Web (Panel Operativo):** `http://localhost:3000`
* **Documentación Interactiva Swagger (`ms-envios`):** `http://localhost:3000/api/envios/docs`
* **Salud de Envíos y conexión a PostgreSQL:** `http://localhost:3000/api/envios/health`
* **Salud del Gateway:** `http://localhost:3000/health`

### Desarrollo del frontend en Windows

Con Docker Compose en ejecución, usa Vite para trabajar con recarga automática. Su proxy reenvía `/api` y `/health` al Gateway local.

```powershell
Set-Location frontend/web
npm.cmd ci
npm.cmd run dev
```

Vite muestra la URL de la vista previa en la terminal. Para comprobar que el frontend compila, ejecuta `npm.cmd run build`. Desde la raíz del repositorio, `docker compose up -d --build --wait frontend` actualiza la versión servida por el Gateway.

Las páginas están en `frontend/web/src/pages`. `App.jsx` registra las rutas y contiene la navegación, el selector de perfil y la alerta global. `api.js` centraliza las solicitudes JSON y conserva el detalle de los errores que devuelve el backend. El módulo de Envíos usa sus endpoints actuales. Liquidaciones, Incidencias y Auditoría tienen páginas independientes listas para que sus responsables integren sus vistas.

El selector envía `X-DB-Role` con uno de los valores `operador`, `liquidador` o `auditor`. Para la integración con el DBA, el backend debe decidir el rol efectivo a partir de una identidad autorizada, validar el perfil solicitado y aplicar los permisos de PostgreSQL. La cabecera solo transporta la selección de la interfaz.

---

## 4. Lógica Implementada a Nivel de Base de Datos (`db-envios`)

1. **Seguridad y RBAC:**
   * `dba_admin`: Administrador del esquema y mantenimiento.
   * `usr_ms_envios`: Usuario usado por FastAPI; tiene permisos `SELECT`, `INSERT`, `UPDATE` y `EXECUTE` sobre procedimientos/funciones, **sin permiso `DELETE` sobre `historial_estados`** para garantizar trazabilidad inmutable.
   * `usr_auditor`: Rol de solo lectura sobre tablas y vistas de auditoría.
2. **Trigger de Control de Aforo (`trg_control_aforo_bodega`):**
   * Impide asignar o ingresar guías en estado `EN_BODEGA` si `ocupacion_actual >= capacidad_maxima` y actualiza automáticamente el contador de ocupación.
3. **Trigger de Máquina de Estados (`trg_validar_estado_guia`):**
   * Valida las transiciones permitidas (`CREADA -> EN_BODEGA -> EN_RUTA -> ENTREGADO / DEVUELTO`), bloquea cambios desde estados finales y registra cada movimiento en `historial_estados`.
4. **Procedimiento Almacenado (`sp_despachar_lote_bodega`):**
   * Despacha de forma atómica todas las guías `EN_BODEGA` de una bodega y transportista hacia `EN_RUTA`, liberando cupo en la bodega.
5. **Función Almacenada (`fn_porcentaje_cumplimiento`):**
   * Calcula el porcentaje de entregas exitosas a tiempo (`fecha_entrega_real <= fecha_entrega_estimada`) por transportista.

---

## 5. Pruebas de Persistencia y Reglas de Negocio

### A. Verificar Persistencia con Volúmenes Docker

Con el proyecto en ejecución, lanza desde PowerShell:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\test_persistencia.ps1
```

La prueba crea una bodega con nombre `PERSISTENCIA-…` por la API de Envíos y la consulta antes de ejecutar `docker compose down`. Luego ejecuta `docker compose up -d --wait`, comprueba que el contenedor de PostgreSQL es nuevo y consulta la bodega por el mismo ID. Compara su nombre, ciudad y capacidad para comprobar que los datos del volumen sobrevivieron al cambio de contenedor.

La API y el panel estarán temporalmente fuera de servicio durante el ciclo. Cada ejecución deja una bodega de prueba identificable en **Envíos y Bodegas → Capacidad de bodegas**. `RemoteSigned` se aplica al proceso de PowerShell de ese comando.

**Resultado del 28 de noviembre de 2026**

| Evidencia | Antes de `down` | Después de `up -d` |
| :--- | :--- | :--- |
| Contenedor `db-envios` | `1a7e911413bb` | `564564a6d4f3` |
| Bodega | `#6 PERSISTENCIA-3557d9d33897` | `#6 PERSISTENCIA-3557d9d33897` |
| Ciudad y capacidad | Barranquilla, 5 cupos | Barranquilla, 5 cupos |

Los seis contenedores quedaron `healthy`. Los tres volúmenes conservaban sus nombres y fechas de creación. PostgreSQL reportó cinco bodegas, nueve guías y veintidós registros de historial, y la bodega de prueba se mostró en el panel de Brave.

La validación de los ocho contenedores y una prueba con datos de Liquidación e Incidencias quedan pendientes hasta que se integren ambos microservicios.

### B. Probar Reglas y Triggers desde la Web o SQL
* **Desde la web (`http://localhost:3000`):**
  1. Crea una bodega con capacidad máxima `2` y registra `2` guías en `EN_BODEGA`.
  2. Intenta registrar una 3.ª guía en esa bodega: el panel mostrará la excepción lanzada por `trg_control_aforo_bodega`.
  3. Cambia una guía a `ENTREGADO` e intenta devolverla a `CREADA`: el panel mostrará el bloqueo de `trg_validar_estado_guia`.
* **Desde `psql` con el script de pruebas:**
  ```powershell
  Get-Content .\scripts\prueba_envios.sql | docker exec -i db-envios psql -U dba_admin -d db_envios
  ```

---

## 6. Sincronización de Datos Semilla en el Equipo

* **Exportar los datos actuales de `db-envios` a un respaldo local (PowerShell):**
  ```powershell
  .\scripts\actualizar_seed_envios.ps1 -SinGit
  ```
* **Restaurar el respaldo semilla en una base de datos con el esquema creado y las tablas vacías:**
  ```powershell
  .\scripts\actualizar_seed_envios.ps1 -Restaurar
  ```
