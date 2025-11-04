#!/usr/bin/env bash
set -euo pipefail

# CONFIG: Reemplace estas IPs por las reales de su red
GC_HOST="0.0.0.0"            # donde escucha el GC sede 2
GC_REP_PORT=5555
GC_PUB_PORT=5560

GA_REPLICA_PORT=6001          # puerto GA réplica en sede 2
GA_PRINCIPAL_ADDR="<IP_SEDE1>:6000"  # dirección del GA principal en sede 1

ACTOR_PRESTAMO_BIND="*:5570" # puerto REP del actor de préstamo sede 2

echo "[SEDE2] Iniciando GA réplica..."
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/gestor_almacenamiento.py replica ${GA_REPLICA_PORT} ${GA_PRINCIPAL_ADDR} &
sleep 1

echo "[SEDE2] Iniciando GC sede 2..."
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/gestor.py ${GC_HOST}:${GC_REP_PORT} ${GC_HOST}:${GC_PUB_PORT} <IP_SEDE2>:5570 &
sleep 1

echo "[SEDE2] Iniciando Actores sede 2..."
# Prestamo (REP)
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/actor.py <IP_SEDE2> ${GC_PUB_PORT} ${GA_PRINCIPAL_ADDR} <IP_SEDE2>:${GA_REPLICA_PORT} ${ACTOR_PRESTAMO_BIND} prestamo &
# Devolucion (SUB)
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/actor.py <IP_SEDE2> ${GC_PUB_PORT} ${GA_PRINCIPAL_ADDR} <IP_SEDE2>:${GA_REPLICA_PORT} - devolucion &
# Renovacion (SUB)
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/actor.py <IP_SEDE2> ${GC_PUB_PORT} ${GA_PRINCIPAL_ADDR} <IP_SEDE2>:${GA_REPLICA_PORT} - renovacion &

echo "[SEDE2] Todos los procesos lanzados."

