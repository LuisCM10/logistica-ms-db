#Requires -Version 5.1

$ErrorActionPreference = 'Stop'
$integrationTest = Join-Path $PSScriptRoot 'test_integracion.py'

python $integrationTest --reiniciar
if ($LASTEXITCODE -ne 0) {
    throw "La prueba de integracion y persistencia termino con codigo $LASTEXITCODE."
}
