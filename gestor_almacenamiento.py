# gestor_almacenamiento.py
import zmq
import sqlite3
import json
import threading
import time
import sys
import os

"""
Uso:
python gestor_almacenamiento.py <rol> <mi_puerto> <ip_otro>:<puerto_otro>

Ejemplos:
  # Gestor principal
  python gestor_almacenamiento.py principal 6000 192.168.1.11:6001

  # Gestor réplica
  python gestor_almacenamiento.py replica 6001 192.168.1.10:6000
"""

# --- Parámetros CLI ---
if len(sys.argv) < 4:
    print("Uso: python gestor_almacenamiento.py <rol> <mi_puerto> <ip_otro>:<puerto_otro>")
    sys.exit(1)

ROLE = sys.argv[1].lower()        # 'principal' o 'replica'
MY_PORT = int(sys.argv[2])
PEER_ADDR = sys.argv[3]           # dirección del otro GA (por ejemplo 192.168.1.11:6001)
PEER_URL = f"tcp://{PEER_ADDR}"

# --- Configuración ---
#DB_PATH = f"library_{ROLE}.db"
DB_PATH = f"library.db"
LOG_FILE = f"pending_ops_{ROLE}.json"

context = zmq.Context()
socket = context.socket(zmq.REP)
socket.bind(f"tcp://*:{MY_PORT}")
print(f"[GA-{ROLE.upper()}] Escuchando en tcp://*:{MY_PORT} | BD: {DB_PATH}")

# --- Inicializar BD si no existe ---
if not os.path.exists(DB_PATH):
    conn = sqlite3.connect(DB_PATH)
    c = conn.cursor()
    c.execute("CREATE TABLE IF NOT EXISTS books(code TEXT PRIMARY KEY, title TEXT, available_copies INT)")
    c.execute("""CREATE TABLE IF NOT EXISTS loans(
                 loan_id INTEGER PRIMARY KEY AUTOINCREMENT,
                 user_id TEXT, book_code TEXT, due_date TEXT, renewals INT)""")
    conn.commit()
    conn.close()

# --- Funciones auxiliares ---
def ejecutar_sql(db_path, query, params=()):
    conn = sqlite3.connect(db_path)
    c = conn.cursor()
    c.execute(query, params)
    conn.commit()
    conn.close()

def save_pending_op(op):
    """Guarda una operación pendiente localmente (solo si soy réplica)."""
    if ROLE != "replica":
        return
    ops = []
    if os.path.exists(LOG_FILE):
        try:
            with open(LOG_FILE, "r") as f:
                ops = json.load(f)
        except:
            ops = []
    ops.append(op)
    with open(LOG_FILE, "w") as f:
        json.dump(ops, f, indent=2)

def replicar_asincrono(op):
    """Envía la operación a la réplica en background (si soy principal)."""
    if ROLE != "principal":
        return
    try:
        time.sleep(1)
        sock = context.socket(zmq.REQ)
        sock.connect(PEER_URL)
        sock.send_string(json.dumps(op))
        _ = sock.recv_string()
        sock.close()
        print(f"[GA-PRINCIPAL] Réplica actualizada: {op['tipo']}")
    except Exception as e:
        print("[GA-PRINCIPAL] Error al replicar:", e)

def enviar_resync():
    """Si soy réplica, intento reenviar operaciones pendientes al principal cuando detecto que está disponible."""
    while ROLE == "replica":
        time.sleep(5)
        if not os.path.exists(LOG_FILE):
            continue
        try:
            with open(LOG_FILE, "r") as f:
                ops = json.load(f)
            if not ops:
                continue

            print(f"[GA-REPLICA] Intentando sincronizar {len(ops)} operaciones pendientes con {PEER_URL}...")
            sock = context.socket(zmq.REQ)
            sock.connect(PEER_URL)
            for op in ops:
                sock.send_string(json.dumps(op))
                _ = sock.recv_string()
                time.sleep(0.5)
            sock.close()

            # limpiar log tras éxito
            with open(LOG_FILE, "w") as f:
                json.dump([], f)
            print("[GA-REPLICA] Sincronización completada ✅")

        except Exception as e:
            print("[GA-REPLICA] No se pudo sincronizar aún:", e)

# --- Hilo de resync automático ---
if ROLE == "replica":
    threading.Thread(target=enviar_resync, daemon=True).start()

# --- Bucle principal ---
while True:
    try:
        raw = socket.recv_string()
        op = json.loads(raw)
        modo = op.get("modo", "write")

        if modo == "read":
            # lectura: devolver resultados
            conn = sqlite3.connect(DB_PATH)
            c = conn.cursor()
            c.execute(op["query"], op.get("params", ()))
            rows = c.fetchall()
            conn.close()
            socket.send_string(json.dumps(rows))
            continue

        # --- escritura normal ---
        print(f"[GA-{ROLE.upper()}] Recibida operación: {op['tipo']}")
        ejecutar_sql(DB_PATH, op["query"], op.get("params", ()))

        if ROLE == "principal":
            threading.Thread(target=replicar_asincrono, args=(op,), daemon=True).start()
        else:
            save_pending_op(op)

        socket.send_string("OK")

    except Exception as e:
        print("[GA] Error:", e)
        socket.send_string("ERROR:" + str(e))

