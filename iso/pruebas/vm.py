#!/usr/bin/env python3
"""Control mínimo de una VM QEMU por QMP: capturas, ratón (tableta absoluta) y teclado.
Uso:
  vm.py shot salida.png
  vm.py click X Y [boton]        (coordenadas en píxeles de la pantalla de la VM)
  vm.py dclick X Y
  vm.py move X Y
  vm.py type "texto"
  vm.py key ctrl-alt-t | ret | tab | esc ...
  vm.py scroll X Y N             (N>0 abajo)
  vm.py cmd '{"execute": ...}'
"""
import json, socket, sys, time, os
from PIL import Image

SOCK = os.environ.get("QMP", "qmp.sock")


class QMP:
    def __init__(self):
        self.s = socket.socket(socket.AF_UNIX)
        self.s.connect(SOCK)
        self.f = self.s.makefile("rw")
        self.f.readline()
        self.cmd({"execute": "qmp_capabilities"})

    def cmd(self, c):
        self.f.write(json.dumps(c) + "\n")
        self.f.flush()
        while True:
            r = json.loads(self.f.readline())
            if "return" in r or "error" in r:
                return r


def tamano(q):
    q.cmd({"execute": "screendump", "arguments": {"filename": os.environ.get("PPM", "/tmp/_vm.ppm")}})
    return Image.open(os.environ.get("PPM", "/tmp/_vm.ppm")).size


def abs_ev(q, x, y):
    w, h = tamano(q)
    return [
        {"type": "abs", "data": {"axis": "x", "value": int(x * 32767 / (w - 1))}},
        {"type": "abs", "data": {"axis": "y", "value": int(y * 32767 / (h - 1))}},
    ]


def boton(q, b, down):
    return {"type": "btn", "data": {"down": down, "button": b}}


KEYMAP = {
    " ": "spc", "\n": "ret", "-": "minus", "=": "equal", ".": "dot", ",": "comma", "/": "slash",
    ";": "semicolon", "'": "apostrophe", "[": "bracket_left", "]": "bracket_right", "\\": "backslash",
    "`": "grave_accent", "\t": "tab",
}
SHIFTED = {
    "_": "minus", "+": "equal", ">": "dot", "<": "comma", "?": "slash", ":": "semicolon", '"': "apostrophe",
    "{": "bracket_left", "}": "bracket_right", "|": "backslash", "~": "grave_accent",
    "!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8", "(": "9", ")": "0",
}


def send_keys(q, keys):
    q.cmd({"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": k} for k in keys]}})


def main():
    q = QMP()
    a = sys.argv[1:]
    op = a[0]
    if op == "shot":
        q.cmd({"execute": "screendump", "arguments": {"filename": os.environ.get("PPM", "/tmp/_vm.ppm")}})
        im = Image.open(os.environ.get("PPM", "/tmp/_vm.ppm"))
        if len(a) > 2:
            im = im.resize((int(im.width * float(a[2])), int(im.height * float(a[2]))))
        im.save(a[1])
        print(im.size)
    elif op in ("click", "dclick", "rclick"):
        x, y = float(a[1]), float(a[2])
        b = "right" if op == "rclick" else (a[3] if len(a) > 3 else "left")
        q.cmd({"execute": "input-send-event", "arguments": {"events": abs_ev(q, x, y)}})
        time.sleep(0.15)
        for _ in range(2 if op == "dclick" else 1):
            q.cmd({"execute": "input-send-event", "arguments": {"events": [boton(q, b, True)]}})
            time.sleep(0.08)
            q.cmd({"execute": "input-send-event", "arguments": {"events": [boton(q, b, False)]}})
            time.sleep(0.12)
    elif op == "move":
        q.cmd({"execute": "input-send-event", "arguments": {"events": abs_ev(q, float(a[1]), float(a[2]))}})
    elif op == "scroll":
        q.cmd({"execute": "input-send-event", "arguments": {"events": abs_ev(q, float(a[1]), float(a[2]))}})
        n = int(a[3])
        for _ in range(abs(n)):
            b = "wheel-down" if n > 0 else "wheel-up"
            q.cmd({"execute": "input-send-event", "arguments": {"events": [boton(q, b, True)]}})
            q.cmd({"execute": "input-send-event", "arguments": {"events": [boton(q, b, False)]}})
            time.sleep(0.05)
    elif op == "type":
        for ch in a[1]:
            if ch.isalpha() and ch.isascii():
                send_keys(q, (["shift"] if ch.isupper() else []) + [ch.lower()])
            elif ch.isdigit():
                send_keys(q, [ch])
            elif ch in KEYMAP:
                send_keys(q, [KEYMAP[ch]])
            elif ch in SHIFTED:
                send_keys(q, ["shift", SHIFTED[ch]])
            else:
                raise SystemExit(f"carácter no soportado: {ch!r}")
            time.sleep(0.04)
    elif op == "key":
        for combo in a[1:]:
            send_keys(q, combo.split("-"))
            time.sleep(0.1)
    elif op == "cmd":
        print(q.cmd(json.loads(a[1])))


if __name__ == "__main__":
    main()
