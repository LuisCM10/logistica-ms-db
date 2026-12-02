#Requires -Version 5.1

$ErrorActionPreference = 'Stop'
$migrations = @(
    @{ Service = 'db-envios'; File = 'envios/05_integridad.sql' }
    @{ Service = 'db-liquidacion'; File = 'liquidacion/05_integridad.sql' }
    @{ Service = 'db-incidencias'; File = 'incidencias/05_integridad.sql' }
)

function Invoke-Compose {
    param([string[]]$Arguments)
    docker compose @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Fallo docker compose $($Arguments -join ' ') (codigo $LASTEXITCODE)."
    }
}

Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    Invoke-Compose -Arguments @('config', '--quiet')
    $writers = Invoke-Compose -Arguments @('ps', '-q', '--status', 'running', 'ms-envios', 'ms-liquidacion', 'ms-incidencias')
    if ($writers) {
        throw 'Deten ms-envios, ms-liquidacion y ms-incidencias antes de migrar y deja PostgreSQL activo.'
    }
    foreach ($migration in $migrations) {
        $service = $migration.Service
        if (-not (Invoke-Compose -Arguments @('ps', '-q', $service))) {
            throw "Inicia $service antes de aplicar la migracion."
        }
        $migration.User = Invoke-Compose -Arguments @('exec', '-T', $service, 'printenv', 'POSTGRES_USER')
        $migration.Database = Invoke-Compose -Arguments @('exec', '-T', $service, 'printenv', 'POSTGRES_DB')
        $path = Join-Path 'infra/db-init' $migration.File
        $sql = Get-Content -LiteralPath $path -Encoding UTF8 -Raw
        # psql ejecuta el archivo completo dentro de una transaccion.
        $migration.Sql = $sql -replace '(?im)^[ \t]*(BEGIN|COMMIT);[ \t]*\r?$', ''
    }

    $runId = [Guid]::NewGuid().ToString('N')
    $backup = Join-Path ([IO.Path]::GetTempPath()) ('cargopulse-migracion-' + $runId)
    New-Item -ItemType Directory -Path $backup | Out-Null
    Write-Host "Respaldos locales en $backup"
    foreach ($migration in $migrations) {
        $service = $migration.Service
        $archive = "$service.dump"
        $remote = "/tmp/cargopulse-$runId-$archive"
        Invoke-Compose -Arguments @('exec', '-T', $service, 'pg_dump', '-Fc', '-U', $migration.User, '-d', $migration.Database, '-f', $remote)
        Invoke-Compose -Arguments @('exec', '-T', $service, 'pg_restore', '--list', $remote) | Out-Null
        Invoke-Compose -Arguments @('cp', "$($service):$remote", (Join-Path $backup $archive))
        Write-Host "Respaldo verificado de $service"
    }

    $OutputEncoding = [Text.UTF8Encoding]::new($false)
    foreach ($migration in $migrations) {
        $service = $migration.Service
        $sql = @("SET LOCAL lock_timeout = '10s';", "SET LOCAL search_path = public;") + @($migration.Sql)
        $sql | docker compose exec -T $service psql -X --single-transaction -v ON_ERROR_STOP=1 -U $migration.User -d $migration.Database -f -
        if ($LASTEXITCODE -ne 0) {
            throw "Fallo la migracion de $service. Los respaldos estan en $backup."
        }
        Write-Host "Migracion aplicada en $service"
    }
    Write-Host 'Revisa las entregas historicas y concilia las incidencias y retenciones previas antes de reactivar el uso operativo.'
}
finally {
    Pop-Location
}
