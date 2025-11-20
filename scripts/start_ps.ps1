# Script PowerShell para iniciar los solicitantes (PS) con terminales separadas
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
$S1_IP = if ($env:S1_IP) { $env:S1_IP } else { "127.0.0.1" }
$S2_IP = if ($env:S2_IP) { $env:S2_IP } else { "127.0.0.1" }
$S1_GC_PORT = if ($env:S1_GC_REP_PORT) { $env:S1_GC_REP_PORT } else { "5555" }
$S2_GC_PORT = if ($env:S2_GC_REP_PORT) { $env:S2_GC_REP_PORT } else { "5555" }
$GC_SEDE1_ADDR = "${S1_IP}:${S1_GC_PORT}"
$GC_SEDE2_ADDR = "${S2_IP}:${S2_GC_PORT}"

Write-Host "[PS] Lanzando solicitantes hacia sede 1 en nuevas ventanas..."
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python solicitante.py PS_S1_A samples/ps_sede1.txt ${S1_IP} ${S1_GC_PORT}; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal
Start-Sleep -Milliseconds 500
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python solicitante.py PS_S1_B samples/ps_sede1.txt ${S1_IP} ${S1_GC_PORT}; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal

Write-Host "[PS] Lanzando solicitantes hacia sede 2 en nuevas ventanas..."
Start-Sleep -Milliseconds 500
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python solicitante.py PS_S2_A samples/ps_sede2.txt ${S2_IP} ${S2_GC_PORT}; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal
Start-Sleep -Milliseconds 500
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$BASE_DIR'; python solicitante.py PS_S2_B samples/ps_sede2.txt ${S2_IP} ${S2_GC_PORT}; Write-Host 'Proceso terminado. Presione cualquier tecla para cerrar...'; $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')" -WindowStyle Normal

Write-Host "[PS] Solicitantes ejecutándose en terminales separadas."

