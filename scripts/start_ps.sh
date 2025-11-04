#!/usr/bin/env bash
set -euo pipefail

# BASE del proyecto (un nivel arriba del directorio scripts)
BASE_DIR="$(cd "$(dirname "$0")"/.. && pwd)"

# CONFIG: apunte cada PS al GC correspondiente
GC_SEDE1_ADDR="<IP_SEDE1>:5555"
GC_SEDE2_ADDR="<IP_SEDE2>:5555"

echo "[PS] Lanzando solicitantes hacia sede 1..."
python ${BASE_DIR}/solicitante.py PS_S1_A ${BASE_DIR}/samples/ps_sede1.txt ${GC_SEDE1_ADDR%:*} ${GC_SEDE1_ADDR#*:} &
python ${BASE_DIR}/solicitante.py PS_S1_B ${BASE_DIR}/samples/ps_sede1.txt ${GC_SEDE1_ADDR%:*} ${GC_SEDE1_ADDR#*:} &

echo "[PS] Lanzando solicitantes hacia sede 2..."
python ${BASE_DIR}/solicitante.py PS_S2_A ${BASE_DIR}/samples/ps_sede2.txt ${GC_SEDE2_ADDR%:*} ${GC_SEDE2_ADDR#*:} &
python ${BASE_DIR}/solicitante.py PS_S2_B ${BASE_DIR}/samples/ps_sede2.txt ${GC_SEDE2_ADDR%:*} ${GC_SEDE2_ADDR#*:} &

echo "[PS] Solicitantes ejecutándose."

