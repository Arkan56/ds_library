#!/usr/bin/env bash
set -euo pipefail

# CONFIG: Reemplace estas IPs por las reales de su red
GC_HOST="0.0.0.0"            # donde escucha el GC sede 1
GC_REP_PORT=5555
GC_PUB_PORT=5560

GA_PRINCIPAL_PORT=6000        # puerto GA principal en sede 1
GA_REPLICA_ADDR="<IP_SEDE2>:6001"  # dirección del GA réplica en sede 2

ACTOR_PRESTAMO_BIND="*:5570" # puerto REP del actor de préstamo sede 1

echo "[SEDE1] Iniciando GA principal..."
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/gestor_almacenamiento.py principal ${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} &
sleep 1

echo "[SEDE1] Iniciando GC sede 1..."
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/gestor.py ${GC_HOST}:${GC_REP_PORT} ${GC_HOST}:${GC_PUB_PORT} <IP_SEDE1>:5570 &
sleep 1

echo "[SEDE1] Iniciando Actores sede 1..."
# Prestamo (REP)
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/actor.py <IP_SEDE1> ${GC_PUB_PORT} <IP_SEDE1>:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} ${ACTOR_PRESTAMO_BIND} prestamo &
# Devolucion (SUB)
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/actor.py <IP_SEDE1> ${GC_PUB_PORT} <IP_SEDE1>:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} - devolucion &
# Renovacion (SUB)
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/actor.py <IP_SEDE1> ${GC_PUB_PORT} <IP_SEDE1>:${GA_PRINCIPAL_PORT} ${GA_REPLICA_ADDR} - renovacion &

echo "[SEDE1] Todos los procesos lanzados."

