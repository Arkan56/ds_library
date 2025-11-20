#!/usr/bin/env bash
set -euo pipefail

# BASE del proyecto (un nivel arriba del directorio scripts)
BASE_DIR="$(cd "$(dirname "$0")"/.. && pwd)"

# Cargar variables desde .env si existe, o desde env.example
if [ -f "$BASE_DIR/.env" ]; then
  set -a; . "$BASE_DIR/.env"; set +a
elif [ -f "$BASE_DIR/env.example" ]; then
  set -a; . "$BASE_DIR/env.example"; set +a
fi

## CONFIG mediante variables de entorno (con defaults)
S1_IP=${S1_IP:-127.0.0.1}
S2_IP=${S2_IP:-127.0.0.1}
S1_GC_PORT=${S1_GC_REP_PORT:-5555}
S2_GC_PORT=${S2_GC_REP_PORT:-5555}
GC_SEDE1_ADDR="${S1_IP}:${S1_GC_PORT}"
GC_SEDE2_ADDR="${S2_IP}:${S2_GC_PORT}"

# Detectar el sistema operativo
if [[ "$OSTYPE" == "msys" || "$OSTYPE" == "win32" || -n "$WINDIR" ]]; then
    # Windows - usar start para abrir nuevas ventanas
    echo "[PS] Lanzando solicitantes hacia sede 1 en nuevas ventanas..."
    start "PS - S1_A" bash -c "python ${BASE_DIR}/solicitante.py PS_S1_A ${BASE_DIR}/samples/ps_sede1.txt ${GC_SEDE1_ADDR%:*} ${GC_SEDE1_ADDR#*:}; read -p 'Presione Enter para cerrar...'"
    sleep 0.5
    start "PS - S1_B" bash -c "python ${BASE_DIR}/solicitante.py PS_S1_B ${BASE_DIR}/samples/ps_sede1.txt ${GC_SEDE1_ADDR%:*} ${GC_SEDE1_ADDR#*:}; read -p 'Presione Enter para cerrar...'"

    echo "[PS] Lanzando solicitantes hacia sede 2 en nuevas ventanas..."
    sleep 0.5
    start "PS - S2_A" bash -c "python ${BASE_DIR}/solicitante.py PS_S2_A ${BASE_DIR}/samples/ps_sede2.txt ${GC_SEDE2_ADDR%:*} ${GC_SEDE2_ADDR#*:}; read -p 'Presione Enter para cerrar...'"
    sleep 0.5
    start "PS - S2_B" bash -c "python ${BASE_DIR}/solicitante.py PS_S2_B ${BASE_DIR}/samples/ps_sede2.txt ${GC_SEDE2_ADDR%:*} ${GC_SEDE2_ADDR#*:}; read -p 'Presione Enter para cerrar...'"
else
    # Linux/Mac - usar terminales según el sistema
    if command -v gnome-terminal &> /dev/null; then
        echo "[PS] Lanzando solicitantes hacia sede 1 en nuevas terminales..."
        gnome-terminal --title="PS - S1_A" -- bash -c "python ${BASE_DIR}/solicitante.py PS_S1_A ${BASE_DIR}/samples/ps_sede1.txt ${GC_SEDE1_ADDR%:*} ${GC_SEDE1_ADDR#*:}; read -p 'Presione Enter para cerrar...'"
        sleep 0.5
        gnome-terminal --title="PS - S1_B" -- bash -c "python ${BASE_DIR}/solicitante.py PS_S1_B ${BASE_DIR}/samples/ps_sede1.txt ${GC_SEDE1_ADDR%:*} ${GC_SEDE1_ADDR#*:}; read -p 'Presione Enter para cerrar...'"

        echo "[PS] Lanzando solicitantes hacia sede 2 en nuevas terminales..."
        sleep 0.5
        gnome-terminal --title="PS - S2_A" -- bash -c "python ${BASE_DIR}/solicitante.py PS_S2_A ${BASE_DIR}/samples/ps_sede2.txt ${GC_SEDE2_ADDR%:*} ${GC_SEDE2_ADDR#*:}; read -p 'Presione Enter para cerrar...'"
        sleep 0.5
        gnome-terminal --title="PS - S2_B" -- bash -c "python ${BASE_DIR}/solicitante.py PS_S2_B ${BASE_DIR}/samples/ps_sede2.txt ${GC_SEDE2_ADDR%:*} ${GC_SEDE2_ADDR#*:}; read -p 'Presione Enter para cerrar...'"
    elif command -v xterm &> /dev/null; then
        echo "[PS] Iniciando solicitantes en nuevas terminales xterm..."
        xterm -T "PS - S1_A" -e bash -c "python ${BASE_DIR}/solicitante.py PS_S1_A ${BASE_DIR}/samples/ps_sede1.txt ${GC_SEDE1_ADDR%:*} ${GC_SEDE1_ADDR#*:}; read -p 'Presione Enter para cerrar...'" &
        sleep 0.5
        xterm -T "PS - S1_B" -e bash -c "python ${BASE_DIR}/solicitante.py PS_S1_B ${BASE_DIR}/samples/ps_sede1.txt ${GC_SEDE1_ADDR%:*} ${GC_SEDE1_ADDR#*:}; read -p 'Presione Enter para cerrar...'" &
        sleep 0.5
        xterm -T "PS - S2_A" -e bash -c "python ${BASE_DIR}/solicitante.py PS_S2_A ${BASE_DIR}/samples/ps_sede2.txt ${GC_SEDE2_ADDR%:*} ${GC_SEDE2_ADDR#*:}; read -p 'Presione Enter para cerrar...'" &
        sleep 0.5
        xterm -T "PS - S2_B" -e bash -c "python ${BASE_DIR}/solicitante.py PS_S2_B ${BASE_DIR}/samples/ps_sede2.txt ${GC_SEDE2_ADDR%:*} ${GC_SEDE2_ADDR#*:}; read -p 'Presione Enter para cerrar...'" &
    else
        echo "ERROR: No se encontró una terminal compatible. Instale gnome-terminal o xterm, o use los scripts PowerShell en Windows."
        exit 1
    fi
fi

echo "[PS] Solicitantes ejecutándose en terminales separadas."

