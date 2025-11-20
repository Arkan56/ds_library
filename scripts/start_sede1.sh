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
# IPs de sedes
S1_IP=${S1_IP:-127.0.0.1}
S2_IP=${S2_IP:-127.0.0.1}

# GC sede 1
GC_HOST=${S1_GC_HOST:-0.0.0.0}
GC_REP_PORT=${S1_GC_REP_PORT:-5555}
GC_PUB_PORT=${S1_GC_PUB_PORT:-5560}

# GA (principal en sede 1, replica en sede 2)
GA_PRINCIPAL_PORT=${S1_GA_PRINCIPAL_PORT:-6000}
GA_REPLICA_PORT=${S2_GA_REPLICA_PORT:-6001}
GA_REPLICA_ADDR="${S2_IP}:${GA_REPLICA_PORT}"

# Actor de préstamo (REP) sede 1
ACTOR_PRESTAMO_BIND=${S1_ACTOR_PRESTAMO_BIND:-*:5570}

# Detectar el sistema operativo
if [[ "$OSTYPE" == "msys" || "$OSTYPE" == "win32" || -n "$WINDIR" ]]; then
    # Windows - usar start para abrir nuevas ventanas
    echo "[SEDE1] Iniciando GA principal en nueva ventana..."
    start "SEDE1 - GA Principal" bash -c "python ${BASE_DIR}/gestor_almacenamiento.py principal ${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR}; read -p 'Presione Enter para cerrar...'"
    sleep 1

    echo "[SEDE1] Iniciando GC sede 1 en nueva ventana..."
    start "SEDE1 - GC" bash -c "python ${BASE_DIR}/gestor.py ${GC_HOST}:${GC_REP_PORT} ${GC_HOST}:${GC_PUB_PORT} ${S1_IP}:${ACTOR_PRESTAMO_BIND##*:}; read -p 'Presione Enter para cerrar...'"
    sleep 1

    echo "[SEDE1] Iniciando Actores sede 1 en nuevas ventanas..."
    # Prestamo (REP)
    start "SEDE1 - Actor Prestamo" bash -c "python ${BASE_DIR}/actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} ${ACTOR_PRESTAMO_BIND} prestamo; read -p 'Presione Enter para cerrar...'"
    sleep 0.5
    # Devolucion (SUB)
    start "SEDE1 - Actor Devolucion" bash -c "python ${BASE_DIR}/actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} - devolucion; read -p 'Presione Enter para cerrar...'"
    sleep 0.5
    # Renovacion (SUB)
    start "SEDE1 - Actor Renovacion" bash -c "python ${BASE_DIR}/actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} - renovacion; read -p 'Presione Enter para cerrar...'"
else
    # Linux/Mac - usar terminales según el sistema
    if command -v gnome-terminal &> /dev/null; then
        echo "[SEDE1] Iniciando GA principal en nueva terminal..."
        gnome-terminal --title="SEDE1 - GA Principal" -- bash -c "python ${BASE_DIR}/gestor_almacenamiento.py principal ${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR}; read -p 'Presione Enter para cerrar...'"
        sleep 1

        echo "[SEDE1] Iniciando GC sede 1 en nueva terminal..."
        gnome-terminal --title="SEDE1 - GC" -- bash -c "python ${BASE_DIR}/gestor.py ${GC_HOST}:${GC_REP_PORT} ${GC_HOST}:${GC_PUB_PORT} ${S1_IP}:${ACTOR_PRESTAMO_BIND##*:}; read -p 'Presione Enter para cerrar...'"
        sleep 1

        echo "[SEDE1] Iniciando Actores sede 1 en nuevas terminales..."
        gnome-terminal --title="SEDE1 - Actor Prestamo" -- bash -c "python ${BASE_DIR}/actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} ${ACTOR_PRESTAMO_BIND} prestamo; read -p 'Presione Enter para cerrar...'"
        sleep 0.5
        gnome-terminal --title="SEDE1 - Actor Devolucion" -- bash -c "python ${BASE_DIR}/actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} - devolucion; read -p 'Presione Enter para cerrar...'"
        sleep 0.5
        gnome-terminal --title="SEDE1 - Actor Renovacion" -- bash -c "python ${BASE_DIR}/actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} - renovacion; read -p 'Presione Enter para cerrar...'"
    elif command -v xterm &> /dev/null; then
        echo "[SEDE1] Iniciando procesos en nuevas terminales xterm..."
        xterm -T "SEDE1 - GA Principal" -e bash -c "python ${BASE_DIR}/gestor_almacenamiento.py principal ${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR}; read -p 'Presione Enter para cerrar...'" &
        sleep 1
        xterm -T "SEDE1 - GC" -e bash -c "python ${BASE_DIR}/gestor.py ${GC_HOST}:${GC_REP_PORT} ${GC_HOST}:${GC_PUB_PORT} ${S1_IP}:${ACTOR_PRESTAMO_BIND##*:}; read -p 'Presione Enter para cerrar...'" &
        sleep 1
        xterm -T "SEDE1 - Actor Prestamo" -e bash -c "python ${BASE_DIR}/actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} ${ACTOR_PRESTAMO_BIND} prestamo; read -p 'Presione Enter para cerrar...'" &
        sleep 0.5
        xterm -T "SEDE1 - Actor Devolucion" -e bash -c "python ${BASE_DIR}/actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} - devolucion; read -p 'Presione Enter para cerrar...'" &
        sleep 0.5
        xterm -T "SEDE1 - Actor Renovacion" -e bash -c "python ${BASE_DIR}/actor.py ${S1_IP} ${GC_PUB_PORT} ${S1_IP}:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} - renovacion; read -p 'Presione Enter para cerrar...'" &
    else
        echo "ERROR: No se encontró una terminal compatible. Instale gnome-terminal o xterm, o use los scripts PowerShell en Windows."
        exit 1
    fi
fi

echo "[SEDE1] Todos los procesos lanzados en terminales separadas."

