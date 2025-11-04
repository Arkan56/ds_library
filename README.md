## Sistema de Biblioteca Distribuida

Este proyecto implementa un flujo distribuido con ZeroMQ para gestionar préstamos, devoluciones y renovaciones de libros.

Componentes:
- **GC (Gestor de Carga)**: recibe solicitudes del Proceso Solicitante (PS) y publica eventos a Actores; para préstamos actúa como proxy síncrono hacia un Actor.
- **Actor**: procesa operaciones; asíncronas (devolución/renovación) vía SUB y síncronas (préstamo) vía REP; valida y actualiza la BD vía Gestor de Almacenamiento (GA).
- **GA (Gestor de Almacenamiento)**: opera la base de datos SQLite y replica operaciones principal→réplica.
- **PS (Proceso Solicitante)**: cliente que envía solicitudes al GC.

BD: `library.db` (SQLite) en el raíz del proyecto.

---

### Requisitos
- Python 3.12+
- Paquete `pyzmq` (incluido en el `venv/` provisto; o instalar: `pip install pyzmq`)

---

### Inicializar Base de Datos (opcional pero recomendado)
Recrea tablas y precarga libros y algunos préstamos. Ejecute desde la raíz del proyecto:

```bash
python db_init.py
```

---

### Levantar Gestores de Almacenamiento (GA)
Ejecutar en dos terminales diferentes:

```bash
# Principal en 6000, replica conocida 6001
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/gestor_almacenamiento.py principal 6000 127.0.0.1:6001

# Réplica en 6001, principal conocido 6000
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/gestor_almacenamiento.py replica   6001 127.0.0.1:6000
```

Notas:
- El GA principal replicará operaciones hacia la réplica de forma asíncrona.
- La réplica almacena operaciones recibidas localmente para reintento si el principal no está disponible.

---

### Levantar Actores (3 por sede)
Argumentos: `<ip_gestor_carga> <puerto_pub> <ip_ga_principal>:<puerto> <ip_ga_replica>:<puerto> <bind_rep_actor_host:puerto> <roles_coma>`

Roles disponibles: `prestamo`, `devolucion`, `renovacion`. Inicie una instancia por rol.

```bash
# Actor de PRESTAMO (requiere REP). Cambiar host:puerto según sede.
python actor.py <ip_gc_sede> 5560 <ip_ga_principal>:6000 <ip_ga_replica>:6001 *:5570 prestamo

# Actor de DEVOLUCION (solo SUB)
python actor.py <ip_gc_sede> 5560 <ip_ga_principal>:6000 <ip_ga_replica>:6001 - devolucion

# Actor de RENOVACION (solo SUB)
python actor.py <ip_gc_sede> 5560 <ip_ga_principal>:6000 <ip_ga_replica>:6001 - renovacion
```

Notas:
- Cuando un actor no necesita REP (devolución/renovación), pase `-` en `<bind_rep_actor_host:puerto>`.
- Para ejecutar todos los roles en una sola instancia, use `prestamo,devolucion,renovacion`.

---

### Levantar Gestor de Carga (GC)
Argumentos: `<bind_rep_ps> <bind_pub_actores> <actor_host:puerto>`

```bash
python /home/sebastian/Escritorio/Proyectos/Villa/Distribuidos/gestor.py *:5555 *:5560 localhost:5570
```

El GC:
- REP en `*:5555` para recibir solicitudes del PS.
- PUB en `*:5560` para publicar eventos a los Actores.
- Para `prestamo`, reenvía al Actor por REQ a `localhost:5570` y responde al PS con esa respuesta.

---

### Enviar Solicitudes desde PS por sede (múltiples PS)
Argumentos: `<PS_NAME> <archivo_solicitudes> [gc_host] [gc_port]`

```bash
# Crear un archivo de solicitudes de ejemplo
cat samples/ps_sede1.txt
cat samples/ps_sede2.txt

# Ejecutar el PS
python solicitante.py PS_S1_A samples/ps_sede1.txt <ip_gc_sede1> 5555
python solicitante.py PS_S2_A samples/ps_sede2.txt <ip_gc_sede2> 5555
```

Formato del archivo de solicitudes (`csv` por línea, sin encabezado):
```
tipo,book_code,user_id
```
Ejemplos de líneas válidas:
```
prestamo,B0001,user1
devolucion,B0001,user1
renovacion,B0002,user3
```

---

### Respuestas esperadas
- `prestamo` (síncrono a través del Actor):
  - Aceptado: `{ "status": "accepted", "op": "prestamo", "due_date": "<ISO+14d>" }`
  - Rechazado (no existe): `{ "status": "rejected", "op": "prestamo", "reason": "El libro no existe" }`
  - Rechazado (sin stock): `{ "status": "rejected", "op": "prestamo", "reason": "No hay ejemplares disponibles" }`
  - Error operativo: `{ "status": "error", "op": "prestamo", "reason": "Fallo al registrar el préstamo" }`

- `devolucion` (aceptación inmediata del GC; el Actor procesa asíncrono por SUB):
  - `{ "status": "accepted", "op": "devolucion", "info": "Recibido. Se registrará asincrónicamente." }`

- `renovacion` (GC responde con nueva fecha, y el Actor aplica la actualización asíncrona):
  - `{ "status": "accepted", "op": "renovacion", "new_due": "<ISO+7d>" }`

---

### Notas y Puertos
- GC REP (PS→GC): `5555` por defecto.
- GC PUB (GC→Actores): `5560` por defecto.
- Actor REP (GC→Actor para préstamos): `5570` por defecto.
- GA Principal/Réplica: `6000`/`6001` en ejemplos.

Todos los puertos/hosts son configurables por argumentos CLI indicados arriba.

---

### Despliegue en tres computadores (recomendado por enunciado)
- Computador A (Sede 1): GC Sede 1 y 3 Actores Sede 1.
  - GC Sede 1: `python gestor.py *:5555 *:5560 <ip_actor_prestamo_s1>:5570`
  - Actores Sede 1:
    - Prestamo: `actor.py <ip_gc_s1> 5560 <ip_ga_principal>:6000 <ip_ga_replica>:6001 *:5570 prestamo`
    - Devolucion: `actor.py <ip_gc_s1> 5560 <ip_ga_principal>:6000 <ip_ga_replica>:6001 - devolucion`
    - Renovacion: `actor.py <ip_gc_s1> 5560 <ip_ga_principal>:6000 <ip_ga_replica>:6001 - renovacion`
  - GA Principal: `gestor_almacenamiento.py principal 6000 <ip_sede2>:6001`

- Computador B (Sede 2): GC Sede 2 y 3 Actores Sede 2 (puertos análogos; cambiar IPs a los de sede 2).
  - GA Réplica: `gestor_almacenamiento.py replica 6001 <ip_sede1>:6000`

- Computador C: Procesos Solicitantes (PS) de ambas sedes.
  - PS Sede 1 apunta a `<ip_gc_s1>:5555` usando `samples/ps_sede1.txt`.
  - PS Sede 2 apunta a `<ip_gc_s2>:5555` usando `samples/ps_sede2.txt`.

Scripts de ayuda (cargan variables desde `.env` si existe o desde `env.example`):
```bash
# Sede 1
bash scripts/start_sede1.sh

# Sede 2
bash scripts/start_sede2.sh

# Solicitantes (tercer computador)
bash scripts/start_ps.sh
```

Para configurar, copia `env.example` a `.env` y ajusta valores:
```bash
cp env.example .env
vi .env
```

También puedes parametrizar IPs y puertos exportando variables antes de ejecutar los scripts:

```bash
# IPs de cada sede
export S1_IP=192.168.1.10
export S2_IP=192.168.1.11

# Puertos GC (REP/PUB)
export S1_GC_REP_PORT=5555
export S1_GC_PUB_PORT=5560
export S2_GC_REP_PORT=5555
export S2_GC_PUB_PORT=5560

# Puertos GA (principal s1, réplica s2)
export S1_GA_PRINCIPAL_PORT=6000
export S2_GA_REPLICA_PORT=6001

# Actor préstamo (REP) por sede
export S1_ACTOR_PRESTAMO_BIND='*:5570'
export S2_ACTOR_PRESTAMO_BIND='*:5570'

# Lanzar cada rol/equipo
bash scripts/start_sede1.sh
bash scripts/start_sede2.sh
bash scripts/start_ps.sh
```

---

### Manejo de fallas y conmutación por error (failover)
- Los Actores usan una lista de GAs ordenada: `[principal, replica]`.
  - Cada operación intenta primero el GA principal; si falla la conexión, intenta automáticamente con la réplica.
  - Esto aplica a todos los roles (préstamo, devolución, renovación).
- La réplica ejecuta un hilo de resincronización: cuando el principal vuelve, reenvía operaciones pendientes y limpia su log.
- Para el cliente (PS/GC) la conmutación es transparente; no es necesario reiniciar procesos.

Prueba sugerida:
1. Con todo funcionando, lance solicitudes `prestamo` y `renovacion`.
2. Mate el proceso de GA principal en sede 1.
3. Envíe más solicitudes: los Actores continuarán usando la réplica de sede 2 automáticamente.
4. Vuelva a levantar el GA principal; la réplica sincronizará operaciones pendientes.


### Solución de problemas
- Si `prestamo` devuelve `Actor no disponible`, revise que el Actor esté corriendo y que GC tenga la dirección correcta `<actor_host:puerto>`.
- Si `devolucion`/`renovacion` no reflejan cambios, verifique conectividad GC PUB → Actor SUB y que GA principal está accesible.
- Para re-crear la base desde cero, ejecute nuevamente `db_init.py` (reiniciará tablas y datos).

---

### Desarrollo rápido
Para iterar rápido sin el `venv/` incluido, instale deps mínimas:

```bash
python -m venv venv && source venv/bin/activate
pip install pyzmq
```


