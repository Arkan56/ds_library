# Script PowerShell para iniciar SEDE 1 con terminales separadas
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

# GC sede 1
$GC_HOST = if ($env:S1_GC_HOST) { $env:S1_GC_HOST } else { "0.0.0.0" }
$GC_REP_PORT = if ($env:S1_GC_REP_PORT) { $env:S1_GC_REP_PORT } else { "5555" }
$GC_PUB_PORT = if ($env:S1_GC_PUB_PORT) { $env:S1_GC_PUB_PORT } else { "5560" }

# GA (principal en sede 1, replica en sede 2)
$GA_PRINCIPAL_PORT = if ($env:S1_GA_PRINCIPAL_PORT) { $env:S1_GA_PRINCIPAL_PORT } else { "6000" }
$GA_REPLICA_PORT = if ($env:S2_GA_REPLICA_PORT) { $env:S2_GA_REPLICA_PORT } else { "6001" }
$GA_REPLICA_ADDR = "${S2_IP}:${GA_REPLICA_PORT}"

# Actor de préstamo (REP) sede 1
$ACTOR_PRESTAMO_BIND = if ($env:S1_ACTOR_PRESTAMO_BIND) { $env:S1_ACTOR_PRESTAMO_BIND } else { "*:5570" }
$ACTOR_PORT = ($ACTOR_PRESTAMO_BIND -split ':')[-1]

Write-Host "[SEDE1] Iniciando GA principal en nueva ventana..."
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python gestor_almacenamiento.py principal ${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR}; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal
Start-Sleep -Seconds 1

Write-Host "[SEDE1] Iniciando GC sede 1 en nueva ventana..."
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python gestor.py ${GC_HOST}:${GC_REP_PORT} ${GC_HOST}:${GC_PUB_PORT} ${S1_IP}:${ACTOR_PORT}; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal
Start-Sleep -Seconds 1

Write-Host "[SEDE1] Iniciando Actores sede 1 en nuevas ventanas..."
# Prestamo (REP)
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} ${ACTOR_PRESTAMO_BIND} prestamo; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal
Start-Sleep -Milliseconds 500

# Devolucion (SUB)
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} - devolucion; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal
Start-Sleep -Milliseconds 500

# Renovacion (SUB)
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} - renovacion; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal

Write-Host "[SEDE1] Todos los procesos lanzados en terminales separadas."

