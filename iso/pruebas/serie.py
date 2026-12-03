#!/usr/bin/env python3
"""Habla con la consola serie de la VM: inicia sesión y ejecuta órdenes.
Uso: serie.py SOCKET USUARIO CLAVE SALIDA "orden1" "orden2" ..."""
import socket, sys, time, re
sock, usuario, clave, salida, *ordenes = sys.argv[1:]
s = socket.socket(socket.AF_UNIX); s.connect(sock); s.settimeout(1)
buf = b""
def leer(hasta, limite):
    global buf
    fin = time.time() + limite
    while time.time() < fin:
        try:
            d = s.recv(65536)
            if d: buf += d
        except socket.timeout:
            pass
        if re.search(hasta, buf.decode("utf-8", "replace")[-4000:]): return True
    return False
def guardar():
    open(salida, "w").write(re.sub(r"\x1b\[[0-9;?]*[a-zA-Z]", "", buf.decode("utf-8", "replace")))
def enviar(t): s.sendall(t.encode() + b"\r")
for intento in range(40):
    enviar("")
    if leer(r"login: ?$", 15): break
guardar()
enviar(usuario); leer(r"[Pp]assword: ?$|[Cc]ontraseña: ?$", 30)
enviar(clave); leer(r"\$ ?$", 60)
for o in ordenes:
    n = abs(hash(o)) % 100000
    enviar(f'{o}; echo "FIN""-{n}"')
    leer(rf"FIN-{n}\r?\n", 300)
    guardar()
guardar()
