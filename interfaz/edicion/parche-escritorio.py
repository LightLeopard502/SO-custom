#!/usr/bin/env python3
"""Pone el modo edición de Aurora en la copia del paquete de escritorio de Plasma.

    python3 parche-escritorio.py <carpeta contents de org.kde.plasma.desktop> <carpeta shell de Aurora>

Cambia solo cuatro cosas de views/Desktop.qml (sin zoom, pastilla de Aurora, panel de widgets de
Aurora y ventana del panel sin el fondo del tema) y copia los archivos QML de Aurora (también
configuration/PanelConfiguration.qml: los ajustes del dock y de la barra de arriba). Si esta versión
de Plasma no tiene alguna de esas líneas, no toca nada y sale con código 2: el modo edición queda el
normal de Plasma, sin romperse nada.
"""
import re
import shutil
import sys
from pathlib import Path

contents = Path(sys.argv[1])
aurora = Path(sys.argv[2])
ruta = contents / "views" / "Desktop.qml"
texto = ruta.read_text()
if "AuroraEdicion" in texto:
    sys.exit(0)

cambios = [
    # 1) el escritorio no se encoge ni sale con marco al editar
    (r"scale: containment\?\.plasmoid\.corona\.editMode \? scaleFactor : 1", "scale: 1"),
    # 2) pastilla de Aurora en vez de la barra de Plasma
    (r"sourceComponent: DesktopEditMode \{\}", "sourceComponent: AuroraEdicion {}"),
    # 3) panel de widgets de Aurora
    (r'Qt\.resolvedUrl\("\.\./explorer/WidgetExplorer\.qml"\)', 'Qt.resolvedUrl("../explorer/AuroraWidgets.qml")'),
    # 4) la ventana del panel sin el fondo del tema (el cristal lo dibuja el panel)
    (r"(\n(\s*)type: PlasmaCore\.Dialog\.Dock\n)",
     r'\1\2backgroundHints: sidePanelStack.state === "widgetExplorer" ? PlasmaCore.Dialog.NoBackground : PlasmaCore.Dialog.StandardBackground\n'),
]
nuevo = texto
for patron, cambio in cambios:
    nuevo, n = re.subn(patron, cambio, nuevo, count=1)
    if n != 1:
        print(f"El escritorio de esta versión de Plasma es distinto ({patron[:40]}…): se deja el modo edición normal.",
              file=sys.stderr)
        sys.exit(2)

for sub in ("views", "explorer", "configuration"):
    for f in (aurora / sub).iterdir():
        shutil.copy2(f, contents / sub / f.name)
ruta.write_text("// Aurora: modo edición propio (AuroraEdicion.qml, AuroraWidgets.qml). Lo pone aurora-bloqueo.\n" + nuevo)
