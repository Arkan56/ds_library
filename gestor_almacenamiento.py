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

# -------------------------------
# Parámetros CLI
# -------------------------------
if len(sys.argv) < 4:
    print("Uso: python gestor_almacenamiento.py <rol> <mi_puerto> <ip_otro>:<puerto_otro>")
    sys.exit(1)

ROLE = sys.argv[1].lower()        # 'principal' o 'replica'
MY_PORT = int(sys.argv[2])
PEER_ADDR = sys.argv[3]
PEER_URL = f"tcp://{PEER_ADDR}"

# -------------------------------
# Configuración
# -------------------------------
DB_PATH = "library.db"
LOG_FILE = f"pending_ops_{ROLE}.json"

context = zmq.Context()
socket = context.socket(zmq.REP)
socket.bind(f"tcp://*:{MY_PORT}")
print(f"[GA-{ROLE.upper()}] Escuchando en tcp://*:{MY_PORT}")

# -------------------------------
# Inicializar BD si no existe
# -------------------------------
if not os.path.exists(DB_PATH):
    conn = sqlite3.connect(DB_PATH)
    c = conn.cursor()
    c.execute("CREATE TABLE IF NOT EXISTS books(code TEXT PRIMARY KEY, title TEXT, available_copies INT)")
    c.execute("""CREATE TABLE IF NOT EXISTS loans(
                 loan_id INTEGER PRIMARY KEY AUTOINCREMENT,
                 user_id TEXT, book_code TEXT, due_date TEXT, renewals INT)""")
    conn.commit()
    conn.close()

# -------------------------------
# Funciones auxiliares
# -------------------------------
def ejecutar_sql(query, params=()):
    conn = sqlite3.connect(DB_PATH)
    c = conn.cursor()
    c.execute(query, params)
    conn.commit()
    conn.close()

def save_pending_op(op):
    """Solo la réplica guarda operaciones cuyo source == 'local'."""
    if ROLE != "replica":
        return
    if op.get("source") != "local":   # ← prevención de loops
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
    """Solo el principal replica operaciones cuyo source == 'local'."""
    if ROLE != "principal":
        return

    if op.get("source") != "local":  # ← no replicar operaciones reinyectadas
        return

    try:
        time.sleep(0.2)
        op2 = dict(op)
        op2["source"] = "principal"  # importante

        sock = context.socket(zmq.REQ)
        sock.connect(PEER_URL)
        sock.send_string(json.dumps(op2))
        _ = sock.recv_string()
        sock.close()

        print(f"[GA-PRINCIPAL] Réplica actualizada: {op['tipo']}")

    except Exception as e:
        print("[GA-PRINCIPAL] Error al replicar:", e)



def enviar_resync():
    """La réplica reenvía solo operaciones source=local al principal."""
    while ROLE == "replica":
        time.sleep(3)

        if not os.path.exists(LOG_FILE):
            continue

        try:
            with open(LOG_FILE, "r") as f:
                ops = json.load(f)

            if not ops:
                continue

            print(f"[GA-REPLICA] Intentando sincronizar {len(ops)} operaciones pendientes...")

            sock = context.socket(zmq.REQ)
            sock.connect(PEER_URL)

            for op in ops:
                op2 = dict(op)
                op2["source"] = "replica"   # ← evita loops
                sock.send_string(json.dumps(op2))
                _ = sock.recv_string()
                time.sleep(0.2)

            sock.close()

            with open(LOG_FILE, "w") as f:
                json.dump([], f)

            print("[GA-REPLICA] Sincronización completada ✅")

        except Exception as e:
            print("[GA-REPLICA] No se pudo sincronizar:", e)


# -------------------------------
# Hilo de resync (solo réplica)
# -------------------------------
if ROLE == "replica":
    threading.Thread(target=enviar_resync, daemon=True).start()

# -------------------------------
# Bucle principal
# -------------------------------
while True:
    try:
        raw = socket.recv_string()
        op = json.loads(raw)
        modo = op.get("modo", "write")
        source = op.get("source")

        # -----------------------
        # Operaciones de lectura
        # -----------------------
        if modo == "read":
            conn = sqlite3.connect(DB_PATH)
            c = conn.cursor()
            c.execute(op["query"], op.get("params", ()))
            rows = c.fetchall()
            conn.close()
            socket.send_string(json.dumps(rows))
            continue

        # -----------------------
        # Operaciones de escritura
        # -----------------------
        print(f"[GA-{ROLE.upper()}] Recibida operación: {op['tipo']} (source={source})")

        ejecutar_sql(op["query"], op.get("params", ()))

        if ROLE == "principal":
            threading.Thread(target=replicar_asincrono, args=(op,), daemon=True).start()
        else:
            save_pending_op(op)

        socket.send_string("OK")

    except Exception as e:
        print("[GA] Error:", e)
        socket.send_string("ERROR:" + str(e))
