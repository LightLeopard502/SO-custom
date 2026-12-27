#!/usr/bin/env python3
"""Cambia el reloj de la pantalla de bloqueo de Plasma por el de Aurora (RelojAurora.qml) y añade la
despedida al desbloquear: el reloj sube, la contraseña baja y el fondo queda ampliado, para que el
escritorio (efecto «aurora_ventanas» de KWin) siga el movimiento desde ahí.

    python3 parche.py <ruta a LockScreenUi.qml>

Toca unas pocas líneas. Si Plasma cambia ese archivo y no las encuentra, no hace nada y sale
con código 2 (la pantalla de bloqueo queda la normal de Plasma, sin romperse nada). La despedida va
aparte: si no encaja, se queda solo el reloj.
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


def despedida(t):
    # 1) al acertar la contraseña, la despedida en vez de salir de golpe
    t, a = re.subn(r"(if \(authenticator\.hadPrompt\) \{\s*\n\s*)Qt\.quit\(\);", r"\1despedida.empezar();", t, count=1)
    # 2) el fondo, ampliado un quinto (y un poco más arriba): el escritorio llega desde ese tamaño
    t, b = re.subn(r"(\n(\s*)WallpaperFader \{\n)(\s*)anchors\.fill: parent\n",
                   r"\1\3id: fondoAurora\n\3width: parent.width; height: parent.height\n"
                   r"\3y: -Math.round(parent.height * 0.038); scale: 1.2\n", t, count=1)
    # 3) el movimiento. El temporizador es el seguro: pase lo que pase, la pantalla se abre
    t, c = re.subn(r"\n    RejectPasswordAnimation \{", """
    ParallelAnimation {
        id: despedida
        function empezar() {
            seguro.start();
            relojSube.to = clock.y - 70;
            entradaBaja.to = mainStack.y + 34;
            start();
        }
        onFinished: Qt.quit()
        NumberAnimation { targets: [mainStack, footer, clock, clockShadow]; property: "opacity"; to: 0; duration: 210; easing.type: Easing.OutQuad }
        NumberAnimation { id: relojSube; target: clock; property: "y"; duration: 250; easing.type: Easing.OutCubic }
        NumberAnimation { id: entradaBaja; target: mainStack; property: "y"; duration: 250; easing.type: Easing.OutCubic }
        NumberAnimation { target: fondoAurora; property: "factor"; to: 0; duration: 250; easing.type: Easing.OutQuad }
    }
    Timer { id: seguro; interval: 500; onTriggered: Qt.quit() }

    RejectPasswordAnimation {""", t, count=1)
    return t if a == b == c == 1 else None


con_despedida = despedida(nuevo)
if con_despedida:
    nuevo = con_despedida
else:
    print("Al desbloquear: esta versión de Plasma es distinta, se abre sin movimiento.", file=sys.stderr)
ruta.write_text("// Aurora: reloj propio (RelojAurora.qml). Lo pone aurora-bloqueo.\n" + nuevo)
