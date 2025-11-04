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

echo "[PS] Lanzando solicitantes hacia sede 1..."
python ${BASE_DIR}/solicitante.py PS_S1_A ${BASE_DIR}/samples/ps_sede1.txt ${GC_SEDE1_ADDR%:*} ${GC_SEDE1_ADDR#*:} &
python ${BASE_DIR}/solicitante.py PS_S1_B ${BASE_DIR}/samples/ps_sede1.txt ${GC_SEDE1_ADDR%:*} ${GC_SEDE1_ADDR#*:} &

echo "[PS] Lanzando solicitantes hacia sede 2..."
python ${BASE_DIR}/solicitante.py PS_S2_A ${BASE_DIR}/samples/ps_sede2.txt ${GC_SEDE2_ADDR%:*} ${GC_SEDE2_ADDR#*:} &
python ${BASE_DIR}/solicitante.py PS_S2_B ${BASE_DIR}/samples/ps_sede2.txt ${GC_SEDE2_ADDR%:*} ${GC_SEDE2_ADDR#*:} &

echo "[PS] Solicitantes ejecutándose."

