# CargoPulse DB — Sistema de Logística y Envíos Basado en Microservicios

Proyecto final de Bases de Datos implementado bajo una arquitectura de **microservicios con bases de datos aisladas** (*Database per Service*), despliegue orquestado con **Docker Compose**, volúmenes persistentes, control de acceso basado en roles (**RBAC**) y reglas de negocio críticas ejecutadas directamente en **PostgreSQL 16** (Triggers, Funciones, Procedimientos Almacenados y Vistas).

---

## 1. Arquitectura del Sistema

El ecosistema divide la operación logística en tres dominios desacoplados:

| Servicio | Puerto Host | Base de Datos | Puerto BD | Responsabilidad Principal |
| :--- | :---: | :--- | :---: | :--- |
| **`frontend`** (Nginx) | `3000` | — | — | Panel operativo web para bodegas, guías, despacho masivo, historial y SLA. |
| **`ms-envios`** (FastAPI) | `8001` | `db-envios` (`db_envios`) | `5433` | Gestión de bodegas, aforo, ciclo de vida de guías, despacho por lotes y cumplimiento SLA. |
| **`ms-liquidacion`** (FastAPI) | `8002` | `db-liquidacion` (`db_liquidacion`) | `5434` | Tarifación por peso/volumen, órdenes de pago y cierres de liquidación. |
| **`ms-incidencias`** (FastAPI) | `8003` | `db-incidencias` (`db_incidencias`) | `5435` | Registro de novedades, bloqueos operativos, reclamos y resolución. |

### Estructura del Repositorio

```text
logistica-ms-db/
├── docker-compose.yml              # Orquestación de contenedores, redes y volúmenes persistentes
├── .env.example                    # Plantilla de variables de entorno
├── README.md                       # Guía de instalación, arquitectura y pruebas
├── frontend/
│   └── index.html                  # Interfaz web interactiva (CargoPulse DB)
├── infra/
│   ├── db-init/
│   │   ├── envios/                 # Scripts de inicialización de db-envios (roles, tablas, triggers, SP, seed)
│   │   ├── liquidacion/            # Scripts de inicialización de db-liquidacion
│   │   └── incidencias/            # Scripts de inicialización de db-incidencias
│   └── nginx/
│       └── frontend.conf           # Configuración de servidor web Nginx
├── scripts/
│   ├── prueba_envios.sql           # Pruebas SQL directas de triggers, funciones y SP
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
Asegúrate de que **Docker Desktop** esté abierto y muestre *Engine running*. Luego levanta las bases de datos, el microservicio y el frontend:

* **Windows (PowerShell):**
  ```powershell
  $env:COMPOSE_BAKE="false"
  docker compose up -d --build db-envios db-liquidacion db-incidencias ms-envios frontend
  ```
* **Linux / macOS:**
  ```bash
  docker compose up -d --build db-envios db-liquidacion db-incidencias ms-envios frontend
  ```

### Paso 4: Verificar el estado de los contenedores
```bash
docker compose ps
```
Confirma que las bases de datos aparezcan como `healthy` y que `ms-envios` y `frontend` estén en estado `Up`.

### Paso 5: Acceder a la aplicación y documentación API
* **Interfaz Web (Panel Operativo):** `http://localhost:3000`
* **Documentación Interactiva Swagger (`ms-envios`):** `http://localhost:8001/docs`
* **Healthcheck (`ms-envios`):** `http://localhost:8001/health`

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
1. Crea una bodega o guía desde `http://localhost:3000`.
2. Detén y elimina los contenedores (**sin** usar `-v` para conservar los volúmenes):
   ```powershell
   docker compose down
   ```
3. Vuelve a levantar el entorno:
   ```powershell
   $env:COMPOSE_BAKE="false"
   docker compose up -d db-envios ms-envios frontend
   ```
4. Recarga `http://localhost:3000` y pulsa **Sincronizar**: los datos creados permanecen intactos gracias al volumen `vol_envios`.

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

* **Exportar los datos actuales de `db-envios` y subirlos a Git (PowerShell):**
  ```powershell
  .\scripts\actualizar_seed_envios.ps1 -MensajeCommit "data(envios): actualizar respaldo semilla"
  ```
* **Restaurar el respaldo semilla en una base de datos ya iniciada:**
  ```powershell
  .\scripts\actualizar_seed_envios.ps1 -Restaurar
  ```
* **Reiniciar las bases de datos desde cero (borrando volúmenes locales):**
  ```powershell
  docker compose down -v
  docker compose up -d --build
  ```