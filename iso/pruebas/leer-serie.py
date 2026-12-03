#!/usr/bin/env python3
"""Guarda en un archivo todo lo que sale por la consola serie de la VM durante N segundos.
Uso: leer-serie.py SOCKET ARCHIVO SEGUNDOS"""
import socket, sys, time
sock, salida, segundos = sys.argv[1], sys.argv[2], float(sys.argv[3])
for _ in range(30):
    try:
        s = socket.socket(socket.AF_UNIX); s.connect(sock); break
    except OSError:
        time.sleep(1)
s.settimeout(1)
fin = time.time() + segundos
with open(salida, "wb") as f:
    while time.time() < fin:
        try:
            d = s.recv(65536)
            if not d: break
            f.write(d); f.flush()
        except socket.timeout:
            pass
