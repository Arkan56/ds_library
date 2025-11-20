# Script PowerShell para iniciar SEDE 2 con terminales separadas
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# BASE del proyecto (un nivel arriba del directorio scripts)
$BASE_DIR = Split-Path -Parent $PSScriptRoot

# Cargar variables desde .env si existe, o desde env.example
$envFile = Join-Path $BASE_DIR ".env"
$envExampleFile = Join-Path $BASE_DIR "env.example"

if (Test-Path $envFile) {
    Get-Content $envFile | ForEach-Object {
        if ($_ -match '^\s*([^#][^=]*)=(.*)$') {
            $name = $matches[1].Trim()
            $value = $matches[2].Trim()
            Set-Item -Path "env:$name" -Value $value
        }
    }
} elseif (Test-Path $envExampleFile) {
    Get-Content $envExampleFile | ForEach-Object {
        if ($_ -match '^\s*([^#][^=]*)=(.*)$') {
            $name = $matches[1].Trim()
            $value = $matches[2].Trim()
            Set-Item -Path "env:$name" -Value $value
        }
    }
}

# CONFIG mediante variables de entorno (con defaults)
# IPs de sedes
$S1_IP = if ($env:S1_IP) { $env:S1_IP } else { "127.0.0.1" }
$S2_IP = if ($env:S2_IP) { $env:S2_IP } else { "127.0.0.1" }

# GC sede 2
$GC_HOST = if ($env:S2_GC_HOST) { $env:S2_GC_HOST } else { "0.0.0.0" }
$GC_REP_PORT = if ($env:S2_GC_REP_PORT) { $env:S2_GC_REP_PORT } else { "5555" }
$GC_PUB_PORT = if ($env:S2_GC_PUB_PORT) { $env:S2_GC_PUB_PORT } else { "5560" }

# GA (principal en sede 1, replica en sede 2)
$GA_REPLICA_PORT = if ($env:S2_GA_REPLICA_PORT) { $env:S2_GA_REPLICA_PORT } else { "6001" }
$GA_PRINCIPAL_PORT = if ($env:S1_GA_PRINCIPAL_PORT) { $env:S1_GA_PRINCIPAL_PORT } else { "6000" }
$GA_PRINCIPAL_ADDR = "${S1_IP}:${GA_PRINCIPAL_PORT}"

# Actor de préstamo (REP) sede 2
$ACTOR_PRESTAMO_BIND = if ($env:S2_ACTOR_PRESTAMO_BIND) { $env:S2_ACTOR_PRESTAMO_BIND } else { "*:5570" }
$ACTOR_PORT = ($ACTOR_PRESTAMO_BIND -split ':')[-1]

Write-Host "[SEDE2] Iniciando GA réplica en nueva ventana..."
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python gestor_almacenamiento.py replica ${GA_REPLICA_PORT} ${GA_PRINCIPAL_ADDR}; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal
Start-Sleep -Seconds 1

Write-Host "[SEDE2] Iniciando GC sede 2 en nueva ventana..."
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python gestor.py ${GC_HOST}:${GC_REP_PORT} ${GC_HOST}:${GC_PUB_PORT} ${S2_IP}:${ACTOR_PORT}; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal
Start-Sleep -Seconds 1

Write-Host "[SEDE2] Iniciando Actores sede 2 en nuevas ventanas..."
# Prestamo (REP)
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python actor.py ${S2_IP} ${GC_PUB_PORT} ${GA_PRINCIPAL_ADDR} ${S2_IP}:${GA_REPLICA_PORT} ${ACTOR_PRESTAMO_BIND} prestamo; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal
Start-Sleep -Milliseconds 500

# Devolucion (SUB)
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python actor.py ${S2_IP} ${GC_PUB_PORT} ${GA_PRINCIPAL_ADDR} ${S2_IP}:${GA_REPLICA_PORT} - devolucion; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal
Start-Sleep -Milliseconds 500

# Renovacion (SUB)
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python actor.py ${S2_IP} ${GC_PUB_PORT} ${GA_PRINCIPAL_ADDR} ${S2_IP}:${GA_REPLICA_PORT} - renovacion; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal

Write-Host "[SEDE2] Todos los procesos lanzados en terminales separadas."

