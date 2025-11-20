import random
import csv
import time
import zmq
from locust import User, task, between, events

# ---------------------------------------------------------
# Cargar operaciones desde CSV
# ---------------------------------------------------------
OPERACIONES = []
with open("operaciones.csv", "r", encoding="utf-8") as f:
    reader = csv.reader(f)
    next(reader)
    for row in reader:
        operacion, book_code, user_id = row
        OPERACIONES.append((operacion, book_code, user_id))

print(f"[Locust] Operaciones cargadas: {len(OPERACIONES)}")


# ---------------------------------------------------------
# Configuración sedes
# ---------------------------------------------------------
SEDES = [
    {"name": "S1", "host": "192.168.10.180", "port": 5555},
    {"name": "S2", "host": "192.168.10.117", "port": 5555},
]

SEDE_PROBABILIDADES = [0.5, 0.5]


# ---------------------------------------------------------
# Cliente ZeroMQ seguro para carga
# ---------------------------------------------------------
class ZMQClient:
    def __init__(self, host, port, sede_name):
        self.sede_name = sede_name
        self.host = host
        self.port = port

        self.context = zmq.Context()

    def send(self, payload):
        inicio = time.time()

        socket = self.context.socket(zmq.REQ)
        socket.RCVTIMEO = 2000  # 2s timeout
        socket.SNDTIMEO = 2000
        socket.connect(f"tcp://{self.host}:{self.port}")

        try:
            socket.send_json(payload)
            reply = socket.recv_json()

            total_ms = int((time.time() - inicio) * 1000)

            events.request.fire(
                request_type="ZMQ",
                name=f"operacion_{self.sede_name}",
                response_time=total_ms,
                response_length=len(str(reply)),
                success=True
            )

        except Exception as e:
            total_ms = int((time.time() - inicio) * 1000)

            events.request.fire(
                request_type="ZMQ",
                name=f"operacion_{self.sede_name}",
                response_time=total_ms,
                response_length=0,
                success=False,
                exception=e
            )

        finally:
            socket.close()


# ---------------------------------------------------------
# Usuario Locust
# ---------------------------------------------------------
class LibraryUser(User):
    wait_time = between(1, 2)

    def on_start(self):
        # Seleccionar sede probabilísticamente
        self.sede = random.choices(SEDES, weights=SEDE_PROBABILIDADES)[0]
        print(f"[Locust] Usuario asignado a sede {self.sede['name']}")

        self.client = ZMQClient(
            host=self.sede["host"],
            port=self.sede["port"],
            sede_name=self.sede["name"]
        )

    @task
    def ejecutar_operacion(self):
        operacion, book_code, user_id = random.choice(OPERACIONES)

        payload = {
            "type": operacion,
            "book_code": book_code,
            "user_id": user_id,
            "ps": f"locust-{random.randint(1, 9999)}",
            "ts": time.time()
        }

        self.client.send(payload)
