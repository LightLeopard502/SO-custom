#!/usr/bin/env python3
"""Cambia el reloj de la pantalla de bloqueo de Plasma por el de Aurora (RelojAurora.qml).

    python3 parche.py <ruta a LockScreenUi.qml>

Toca solo dos líneas. Si Plasma cambia ese archivo y no las encuentra, no hace nada y sale
con código 2 (la pantalla de bloqueo queda la normal de Plasma, sin romperse nada).
"""
import re
import sys
from pathlib import Path

ruta = Path(sys.argv[1])
texto = ruta.read_text()
if "RelojAurora" in texto:
    sys.exit(0)
nuevo, n1 = re.subn(r"(\n\s*)Clock \{(\s*\n\s*id: clock\b)", r"\1RelojAurora {\2", texto, count=1)
# arriba de la pantalla, en vez de entre la foto y el borde
nuevo, n2 = re.subn(r"(\n(\s*)y: )\(mainBlock\.userList\.y \+ mainStack\.y\)\s*/\s*2 - height\s*/\s*2",
                    r"\1Math.round(lockScreenRoot.height * 0.075)", nuevo, count=1)
if n1 != 1 or n2 != 1:
    print("La pantalla de bloqueo de esta versión de Plasma es distinta: se deja la normal.", file=sys.stderr)
    sys.exit(2)
ruta.write_text("// Aurora: reloj propio (RelojAurora.qml). Lo pone aurora-bloqueo.\n" + nuevo)
