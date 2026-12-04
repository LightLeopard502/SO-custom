#!/usr/bin/env python3
"""Pone lo de Aurora en la copia del escritorio de Plasma (org.kde.desktopcontainment).

    python3 parche-contenedor.py <carpeta contents/ui del escritorio> <carpeta contenedor de Aurora>

En «Editar widgets»: cada widget tiembla y lleva la insignia roja (AuroraTemblor.qml), el hueco
al arrastrar es el de Aurora (HuecoAurora.qml) y al pasar el ratón sale lo de Aurora
(ConfigOverlay.qml: tamaño, ajustes y quitar). Si esta versión de Plasma no tiene las líneas
esperadas, no toca nada y sale con código 2.
"""
import re
import shutil
import sys
from pathlib import Path

ui = Path(sys.argv[1])
aurora = Path(sys.argv[2])
ruta = ui / "main.qml"
texto = ruta.read_text()
if "AuroraTemblor" in texto:
    sys.exit(0)

cambios = [
    (r'(\n(\s*)configOverlaySource: "ConfigOverlay\.qml"\n)',
     r'\1\2AuroraTemblor { parent: appletContainer; contenedor: appletContainer; activo: appletsLayout.editMode }\n'),
    (r"placeHolder: ContainmentLayoutManager\.PlaceHolder \{\}", "placeHolder: HuecoAurora {}"),
]
nuevo = texto
for patron, cambio in cambios:
    nuevo, n = re.subn(patron, cambio, nuevo, count=1)
    if n != 1:
        print(f"El escritorio de esta versión de Plasma es distinto ({patron[:40]}…): se deja el normal.", file=sys.stderr)
        sys.exit(2)

for f in aurora.iterdir():
    shutil.copy2(f, ui / f.name)
ruta.write_text("// Aurora: widgets que tiemblan, hueco y ajustes propios en «Editar widgets». Lo pone aurora-bloqueo.\n" + nuevo)
