#Requires -Version 5.1

$ErrorActionPreference = 'Stop'
$gateway = 'http://127.0.0.1:3000/api/envios'
$password = if ($env:ROLE_OPERADOR_PASSWORD) { $env:ROLE_OPERADOR_PASSWORD } else { 'operador-demo-2026' }
$headers = @{ 'X-DB-Role' = 'operador'; 'X-Role-Password' = $password }

function Invoke-Compose {
    param([string[]]$Arguments)

    docker compose @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Fallo docker compose $($Arguments -join ' ') (codigo $LASTEXITCODE)."
    }
}

function Wait-Envios {
    $limite = [DateTime]::UtcNow.AddSeconds(30)
    $detalle = 'El servicio no devolvio el estado esperado.'

    do {
        try {
            $salud = Invoke-RestMethod -Uri "$gateway/health" -Headers $headers -TimeoutSec 5
            if ($salud.status -eq 'ok' -and $salud.service -eq 'ms-envios') {
                return
            }
        }
        catch {
            $detalle = $_.Exception.Message
        }
        Start-Sleep -Seconds 1
    } while ([DateTime]::UtcNow -lt $limite)

    throw "ms-envios no respondio por el Gateway. $detalle"
}

function Get-Bodega {
    param([int]$Id)

    $bodegas = Invoke-RestMethod -Uri "$gateway/bodegas" -Headers $headers -TimeoutSec 10
    $resultados = @($bodegas | Where-Object { $_.id_bodega -eq $Id })
    if ($resultados.Count -ne 1) {
        throw "No se encontro una bodega unica con el ID $Id."
    }
    return $resultados[0]
}

Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    [string]$contenedorAntes = Invoke-Compose -Arguments @('ps', '-q', 'db-envios')
    if ([string]::IsNullOrWhiteSpace($contenedorAntes)) {
        throw 'Levanta el proyecto con docker compose up -d --build --wait antes de ejecutar la prueba.'
    }
    Wait-Envios

    $marca = 'PERSISTENCIA-' + [Guid]::NewGuid().ToString('N').Substring(0, 12)
    $datos = @{ nombre = $marca; ciudad = 'Barranquilla'; capacidad_maxima = 5 }
    $creada = Invoke-RestMethod -Uri "$gateway/bodegas" -Headers $headers -Method Post -ContentType 'application/json' -Body ($datos | ConvertTo-Json -Compress) -TimeoutSec 15
    $antes = Get-Bodega -Id $creada.id_bodega
    if ($antes.nombre -ne $marca -or $antes.ciudad -ne $datos.ciudad -or $antes.capacidad_maxima -ne $datos.capacidad_maxima) {
        throw 'El registro consultado antes del reinicio difiere de los datos enviados.'
    }

    Write-Host "Antes: bodega #$($antes.id_bodega) $($antes.nombre) en db-envios $contenedorAntes"
    try {
        Invoke-Compose -Arguments @('down')
    }
    finally {
        Invoke-Compose -Arguments @('up', '-d', '--wait', '--wait-timeout', '120')
    }

    [string]$contenedorDespues = Invoke-Compose -Arguments @('ps', '-q', 'db-envios')
    if ([string]::IsNullOrWhiteSpace($contenedorDespues) -or $contenedorDespues -eq $contenedorAntes) {
        throw 'La prueba requiere un contenedor nuevo para db-envios.'
    }

    Wait-Envios
    $despues = Get-Bodega -Id $antes.id_bodega
    if ($despues.nombre -ne $antes.nombre -or $despues.ciudad -ne $antes.ciudad -or $despues.capacidad_maxima -ne $antes.capacidad_maxima) {
        throw 'La bodega recuperada difiere del registro previo al reinicio.'
    }

    Write-Host "Despues: bodega #$($despues.id_bodega) $($despues.nombre) en db-envios $contenedorDespues"
    Write-Host "Persistencia verificada. Bodega conservada: $($despues.nombre)." -ForegroundColor Green
}
finally {
    Pop-Location
}
