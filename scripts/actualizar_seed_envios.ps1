param(
    [string]$MensajeCommit = "chore(db-envios): update seed data dump and sync sequences",
    [switch]$Restaurar,
    [switch]$SinGit
)

$ErrorActionPreference = "Stop"

$ContenedorBD = "db-envios"
$UsuarioBD = "dba_admin"
$NombreBD = "db_envios"
$RutaSalida = ".\infra\db-init\envios\03_respaldo_envios_datos.sql"

$InicioRestauracion = @(
    'BEGIN;'
    ''
    '-- La ocupacion de las bodegas ya forma parte del respaldo.'
    'ALTER TABLE public.guias DISABLE TRIGGER trg_control_aforo_bodega;'
    ''
)
$FinRestauracion = @(
    ''
    'ALTER TABLE public.guias ENABLE TRIGGER trg_control_aforo_bodega;'
    'COMMIT;'
)

# Verifica que el contenedor exista y este corriendo
$estadoContenedor = docker ps --filter "name=^/${ContenedorBD}$" --format "{{.Names}}"
if (-not $estadoContenedor) {
    throw "El contenedor '$ContenedorBD' no esta en ejecucion. Levanta primero Docker Compose."
}

$rutaAbsoluta = (Resolve-Path ".").Path + "\infra\db-init\envios\03_respaldo_envios_datos.sql"
$utf8SinBom = [System.Text.UTF8Encoding]::new($false)

if ($Restaurar) {
    if (-not (Test-Path $RutaSalida)) {
        throw "No se encontro el archivo '$RutaSalida' para restaurar."
    }

    Write-Host "Restaurando '$RutaSalida' en $ContenedorBD ($NombreBD)..." -ForegroundColor Cyan
    docker exec $ContenedorBD psql -v ON_ERROR_STOP=1 -U $UsuarioBD -d $NombreBD -f /docker-entrypoint-initdb.d/03_respaldo_envios_datos.sql
    if ($LASTEXITCODE -ne 0) {
        throw "La restauracion fallo. Revisa el error de PostgreSQL."
    }

    Write-Host "Restauracion completada." -ForegroundColor Green
    exit 0
}

Write-Host "1. Exportando datos desde $ContenedorBD ($NombreBD)..." -ForegroundColor Cyan
$sqlDump = docker exec -i $ContenedorBD pg_dump -U $UsuarioBD -d $NombreBD --data-only --inserts --column-inserts

if ($LASTEXITCODE -ne 0 -or -not $sqlDump) {
    throw "pg_dump no pudo generar el respaldo. Revisa la base de datos o el contenedor."
}

# pg_dump ya incluye los valores de las secuencias.
$contenidoFinal = $InicioRestauracion + @($sqlDump) + $FinRestauracion
[System.IO.File]::WriteAllLines($rutaAbsoluta, $contenidoFinal, $utf8SinBom)
Write-Host "Archivo de respaldo actualizado: $RutaSalida" -ForegroundColor Green

if ($SinGit) {
    Write-Host "Modo -SinGit activado: se omite commit y push." -ForegroundColor Yellow
    exit 0
}

Write-Host "2. Revisando cambios en Git..." -ForegroundColor Cyan
git add $RutaSalida

$cambiosPendientes = git status --porcelain $RutaSalida
if (-not $cambiosPendientes) {
    Write-Host "No hay cambios nuevos en $RutaSalida respecto al ultimo commit." -ForegroundColor Yellow
    exit 0
}

Write-Host "3. Haciendo commit y push..." -ForegroundColor Cyan
git commit -m $MensajeCommit
git push

Write-Host "Listo: respaldo con secuencias sincronizadas y subido a Git." -ForegroundColor Green
