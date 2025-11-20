# actor.py
import zmq
import json
import sys
from datetime import datetime, timedelta
import threading

def send_to_ga(op, ga_addresses):
    """Envía operación al GA principal o a la réplica si el principal falla."""
    context = zmq.Context.instance()
    TIMEOUT_MS = 3000
    for addr in ga_addresses:
        try:
            sock = context.socket(zmq.REQ)
            # --- Configuración de Timeouts Añadida ---
            sock.setsockopt(zmq.LINGER, 0)
            sock.setsockopt(zmq.RCVTIMEO, TIMEOUT_MS) 
            sock.setsockopt(zmq.SNDTIMEO, TIMEOUT_MS)
            # ----------------------------------------
            sock.connect(addr)
            sock.send_string(json.dumps(op))
            reply = sock.recv_string()
            sock.close()
            # Para lecturas, el GA responde un JSON con filas
            if op.get("modo") == "read":
                try:
                    return json.loads(reply)
                except:
                    return []
            if "OK" in reply:
                return True
        except Exception as e:
            print(f"[Actor] Error al conectar con {addr}: {e}")
            continue
    print(f"[Actor] No hay GA disponible. Operación perdida: {op.get('tipo', 'desconocida')}")
    return False


def handle_devolucion(data, ga_addresses):
    code = data.get("book_code")
    user = data.get("user_id")

    # Validar existencia de préstamo mediante el GA
    read_op = {
        "modo": "read",
        "query": "SELECT loan_id FROM loans WHERE book_code=? AND user_id=?",
        "params": (code, user)
    }
    result = send_to_ga(read_op, ga_addresses)
    if not result:
        print(f"[Actor] Devolución ignorada: no hay préstamo activo de {code} para {user}")
        return

    loan_id = result[0][0]
    op1 = {
        "tipo": "devolucion",
        "query": "DELETE FROM loans WHERE loan_id=?",
        "params": (loan_id,)
    }
    op2 = {
        "tipo": "sumar_copia",
        "query": "UPDATE books SET available_copies = available_copies + 1 WHERE code=?",
        "params": (code,)
    }

    send_to_ga(op1, ga_addresses)
    send_to_ga(op2, ga_addresses)
    print(f"[Actor] Devolución procesada correctamente para libro {code} de {user}")


def handle_renovacion(data, ga_addresses):
    code = data.get("book_code")
    user = data.get("user_id")
    new_due = data.get("new_due", (datetime.now() + timedelta(days=7)).isoformat())

    # Leer datos del préstamo desde GA
    read_op = {
        "modo": "read",
        "query": "SELECT loan_id, renewals FROM loans WHERE book_code=? AND user_id=?",
        "params": (code, user)
    }
    result = send_to_ga(read_op, ga_addresses)
    if not result:
        print(f"[Actor] Renovación ignorada: no existe préstamo de {code} para {user}")
        return

    loan_id, renewals = result[0]
    if renewals >= 2:
        print(f"[Actor] Renovación DENEGADA: {user} ya tiene {renewals} renovaciones para {code}")
        return

    op = {
        "tipo": "renovacion",
        "query": "UPDATE loans SET due_date=?, renewals=renewals+1 WHERE loan_id=?",
        "params": (new_due, loan_id)
    }

    send_to_ga(op, ga_addresses)
    print(f"[Actor] Renovación ACEPTADA: {code} para {user}, nueva fecha {new_due}")


def handle_prestamo(data, ga_addresses):
    code = data.get("book_code")
    user = data.get("user_id")

    # Validar existencia del libro y disponibilidad
    read_op = {
        "modo": "read",
        "query": "SELECT available_copies FROM books WHERE code=?",
        "params": (code,)
    }
    result = send_to_ga(read_op, ga_addresses)

    if not result:
        return {"status": "rejected", "op": "prestamo", "reason": "El libro no existe"}

    available = result[0][0]
    if available <= 0:
        return {"status": "rejected", "op": "prestamo", "reason": "No hay ejemplares disponibles"}

    due = (datetime.now() + timedelta(days=14)).isoformat()

    # Registrar préstamo y descontar ejemplar
    op1 = {
        "tipo": "prestamo_insert",
        "query": "INSERT INTO loans(book_code, user_id, due_date, renewals) VALUES (?,?,?,0)",
        "params": (code, user, due)
    }
    op2 = {
        "tipo": "prestamo_descontar",
        "query": "UPDATE books SET available_copies = available_copies - 1 WHERE code=?",
        "params": (code,)
    }

    ok1 = send_to_ga(op1, ga_addresses)
    ok2 = send_to_ga(op2, ga_addresses)

    if ok1 and ok2:
        return {"status": "accepted", "op": "prestamo", "due_date": due}
    else:
        return {"status": "error", "op": "prestamo", "reason": "Fallo al registrar el préstamo"}


def run(gc_host="localhost", gc_pub_port=5560, ga_addresses=[], actor_bind_rep="*:5570", roles=("prestamo","devolucion","renovacion")):
    """Suscribe el actor al GC (SUB) según roles y opcionalmente expone REP para préstamos."""
    context = zmq.Context()

    # SUB para operaciones asincrónicas
    sub = None
    if ("devolucion" in roles) or ("renovacion" in roles):
        sub = context.socket(zmq.SUB)
        sub.connect(f"tcp://{gc_host}:{gc_pub_port}")
        if "devolucion" in roles:
            sub.setsockopt_string(zmq.SUBSCRIBE, "devolucion")
        if "renovacion" in roles:
            sub.setsockopt_string(zmq.SUBSCRIBE, "renovacion")

    # REP para operaciones síncronas de préstamo
    rep = None
    if "prestamo" in roles:
        rep = context.socket(zmq.REP)
        rep.bind(f"tcp://{actor_bind_rep}")

    if sub is not None:
        print(f"[Actor] Suscrito a Gestor de Carga en tcp://{gc_host}:{gc_pub_port}")
    print(f"[Actor] Usando GA(s): {', '.join(ga_addresses)}")
    if rep is not None:
        print(f"[Actor] REP de préstamos escuchando en tcp://{actor_bind_rep}")
    print(f"[Actor] Roles activos: {', '.join(roles)}")

    poller = zmq.Poller()
    if sub is not None:
        poller.register(sub, zmq.POLLIN)
    if rep is not None:
        poller.register(rep, zmq.POLLIN)

    while True:
        try:
            events = dict(poller.poll())

            if sub is not None and sub in events:
                raw = sub.recv_string()
                topic, payload = raw.split(" ", 1)
                data = json.loads(payload)

                if topic == "devolucion":
                    handle_devolucion(data, ga_addresses)
                elif topic == "renovacion":
                    handle_renovacion(data, ga_addresses)

            if rep is not None and rep in events:
                req = rep.recv_string()
                try:
                    payload = json.loads(req)
                except Exception:
                    rep.send_string(json.dumps({"status": "error", "reason": "JSON inválido"}))
                    continue

                if payload.get("type") == "prestamo":
                    resp = handle_prestamo(payload, ga_addresses)
                    rep.send_string(json.dumps(resp))
                else:
                    rep.send_string(json.dumps({"status": "error", "reason": "tipo desconocido"}))

        except KeyboardInterrupt:
            print("Actor detenido.")
            break
        except Exception as e:
            print("[Actor] Error:", e)


if __name__ == "__main__":
    if len(sys.argv) < 7:
        print("Uso: python actor.py <ip_gestor_carga> <puerto_pub> <ip_ga_principal>:<puerto> <ip_ga_replica>:<puerto> <bind_rep_actor_host:puerto> <roles_coma>")
        sys.exit(1)

    gc_host = sys.argv[1]
    gc_port = int(sys.argv[2])
    ga_primary = sys.argv[3]
    ga_replica = sys.argv[4]
    actor_bind = sys.argv[5]
    roles_arg = sys.argv[6]
    roles = tuple(r.strip().lower() for r in roles_arg.split(",") if r.strip())

    ga_addresses = [f"tcp://{ga_primary}", f"tcp://{ga_replica}"]
    run(gc_host, gc_port, ga_addresses, actor_bind, roles)
