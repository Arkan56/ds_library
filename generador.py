# generar_operaciones.py
import sqlite3
import random
import csv

DB = "library.db"
OUTPUT = "operaciones.csv"

def generar_operaciones():
    conn = sqlite3.connect(DB)
    c = conn.cursor()

    # Libros disponibles para préstamos
    c.execute("SELECT code FROM books WHERE available_copies > 0")
    disponibles = [row[0] for row in c.fetchall()]

    # Préstamos activos (para renovaciones y devoluciones)
    c.execute("SELECT book_code, user_id FROM loans")
    prestamos_activos = c.fetchall()

    # Usuarios posibles
    usuarios = [f"user{i}" for i in range(50)]

    operaciones = []

    # ---------- 1. Generar PRÉSTAMOS ----------
    num_prestamos = 1500
    for _ in range(num_prestamos):
        book = random.choice(disponibles)
        user = random.choice(usuarios)
        operaciones.append(("prestamo", book, user))

    # ---------- 2. Generar RENOVACIONES ----------
    num_renovaciones = 750
    for _ in range(num_renovaciones):
        if prestamos_activos:
            book, user = random.choice(prestamos_activos)
            operaciones.append(("renovacion", book, user))

    # ---------- 3. Generar DEVOLUCIONES ----------
    num_devoluciones = 750
    for _ in range(num_devoluciones):
        if prestamos_activos:
            book, user = random.choice(prestamos_activos)
            operaciones.append(("devolucion", book, user))

    # Mezclar todo para que queden desordenadas
    random.shuffle(operaciones)

    # Guardar CSV
    with open(OUTPUT, "w", newline="") as f:
        writer = csv.writer(f)
        for op in operaciones:
            writer.writerow(op)

    print(f"[OK] Archivo generado: {OUTPUT}")
    print(f"Total operaciones: {len(operaciones)}")

if __name__ == "__main__":
    generar_operaciones()
