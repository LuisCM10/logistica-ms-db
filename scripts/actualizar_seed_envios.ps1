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

$SqlSyncSecuencias = @"

-- Sincronizacion automatica de secuencias SERIAL / IDENTITY
DO \$\$
DECLARE
    r RECORD;
    seq_name TEXT;
    max_id BIGINT;
BEGIN
    FOR r IN
        SELECT
            c.table_name,
            c.column_name
        FROM information_schema.columns c
        JOIN information_schema.tables t
          ON t.table_schema = c.table_schema
         AND t.table_name = c.table_name
        WHERE c.table_schema = 'public'
          AND t.table_type = 'BASE TABLE'
          AND (
              c.column_default LIKE 'nextval(%'
              OR c.is_identity = 'YES'
          )
    LOOP
        seq_name := pg_get_serial_sequence(format('%I.%I', 'public', r.table_name), r.column_name);
        IF seq_name IS NOT NULL THEN
            EXECUTE format('SELECT COALESCE(MAX(%I), 0) FROM %I.%I', r.column_name, 'public', r.table_name)
                INTO max_id;

            IF max_id > 0 THEN
                PERFORM setval(seq_name, max_id, true);
            ELSE
                PERFORM setval(seq_name, 1, false);
            END IF;
        END IF;
    END LOOP;
END
\$\$;
"@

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

    Write-Host "1. Restaurando '$RutaSalida' en $ContenedorBD ($NombreBD)..." -ForegroundColor Cyan
    Get-Content $RutaSalida | docker exec -i $ContenedorBD psql -v ON_ERROR_STOP=1 -U $UsuarioBD -d $NombreBD

    Write-Host "2. Sincronizando secuencias tras la restauracion..." -ForegroundColor Cyan
    $SqlSyncSecuencias | docker exec -i $ContenedorBD psql -v ON_ERROR_STOP=1 -U $UsuarioBD -d $NombreBD

    Write-Host "Restauracion y sincronizacion de secuencias completadas." -ForegroundColor Green
    exit 0
}

Write-Host "1. Exportando datos desde $ContenedorBD ($NombreBD)..." -ForegroundColor Cyan
$sqlDump = docker exec -i $ContenedorBD pg_dump -U $UsuarioBD -d $NombreBD --data-only --inserts --column-inserts

if (-not $sqlDump) {
    throw "pg_dump no devolvio contenido. Revisa la base de datos o el contenedor."
}

# Une el volcado de datos con el bloque de sincronizacion de secuencias
$contenidoFinal = @($sqlDump) + @($SqlSyncSecuencias)
[System.IO.File]::WriteAllLines($rutaAbsoluta, $contenidoFinal, $utf8SinBom)
Write-Host "Archivo actualizado con sincronizacion de secuencias en: $RutaSalida" -ForegroundColor Green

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