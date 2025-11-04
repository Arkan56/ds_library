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

# GC sede 2
GC_HOST=${S2_GC_HOST:-0.0.0.0}
GC_REP_PORT=${S2_GC_REP_PORT:-5555}
GC_PUB_PORT=${S2_GC_PUB_PORT:-5560}

# GA (principal en sede 1, replica en sede 2)
GA_REPLICA_PORT=${S2_GA_REPLICA_PORT:-6001}
GA_PRINCIPAL_PORT=${S1_GA_PRINCIPAL_PORT:-6000}
GA_PRINCIPAL_ADDR="${S1_IP}:${GA_PRINCIPAL_PORT}"

# Actor de préstamo (REP) sede 2
ACTOR_PRESTAMO_BIND=${S2_ACTOR_PRESTAMO_BIND:-*:5570}

echo "[SEDE2] Iniciando GA réplica..."
python ${BASE_DIR}/gestor_almacenamiento.py replica ${GA_REPLICA_PORT} ${GA_PRINCIPAL_ADDR} &
sleep 1

echo "[SEDE2] Iniciando GC sede 2..."
python ${BASE_DIR}/gestor.py ${GC_HOST}:${GC_REP_PORT} ${GC_HOST}:${GC_PUB_PORT} ${S2_IP}:${ACTOR_PRESTAMO_BIND##*:} &
sleep 1

echo "[SEDE2] Iniciando Actores sede 2..."
# Prestamo (REP)
python ${BASE_DIR}/actor.py ${S2_IP} ${GC_PUB_PORT} ${GA_PRINCIPAL_ADDR} ${S2_IP}:${GA_REPLICA_PORT} ${ACTOR_PRESTAMO_BIND} prestamo &
# Devolucion (SUB)
python ${BASE_DIR}/actor.py ${S2_IP} ${GC_PUB_PORT} ${GA_PRINCIPAL_ADDR} ${S2_IP}:${GA_REPLICA_PORT} - devolucion &
# Renovacion (SUB)
python ${BASE_DIR}/actor.py ${S2_IP} ${GC_PUB_PORT} ${GA_PRINCIPAL_ADDR} ${S2_IP}:${GA_REPLICA_PORT} - renovacion &

echo "[SEDE2] Todos los procesos lanzados."

