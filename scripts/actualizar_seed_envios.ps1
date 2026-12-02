#Requires -Version 5.1
param([switch]$Restaurar,[switch]$SinGit)
$ErrorActionPreference='Stop'
if ($Restaurar) { throw 'No restaure un dump sobre bases activas. Use una instancia vacía y un respaldo compatible con su esquema; consulte README.' }
$dest = Join-Path $PSScriptRoot '..\backups'
New-Item -ItemType Directory -Force -Path $dest | Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
foreach ($domain in @('envios','liquidacion','incidencias')) {
    $container="db-$domain"; $db="db_$domain"
    docker compose exec -T $container pg_dump -U dba_admin -d $db -Fc -f "/tmp/$db-$stamp.dump"
    if ($LASTEXITCODE -ne 0) { throw "Fallo respaldo $db" }
    docker cp "${container}:/tmp/$db-$stamp.dump" (Join-Path $dest "$db-$stamp.dump")
    if ($LASTEXITCODE -ne 0) { throw "Fallo copia $db" }
    docker compose exec -T $container rm "/tmp/$db-$stamp.dump"
}
Write-Host "Respaldos guardados en $dest. No se modifican semillas ni se suben datos a Git."
