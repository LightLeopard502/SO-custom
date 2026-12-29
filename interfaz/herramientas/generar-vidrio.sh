#!/usr/bin/env bash
# Compila el shader del vidrio líquido y reparte el original (interfaz/vidrio) a cada sitio que lo usa.
# Hace falta «qsb» (paquete qt6-shader-baker). Solo para quien toque el código: el resultado va en el repo.
set -euo pipefail
cd "$(dirname "$0")/.."
QSB="${QSB:-$(command -v qsb || echo /usr/lib/qt6/bin/qsb)}"
$QSB --glsl "100 es,120,150" --hlsl 50 --msl 12 -o vidrio/vidrio.frag.qsb vidrio/vidrio.frag
for d in widgets/org.aurora.dock widgets/org.aurora.{portapapeles,equipo,calendario,foco,ia,proyectos,red,servidores}; do
    cp vidrio/VidrioLiquido.qml vidrio/vidrio.frag.qsb "$d/contents/ui/"
done
for d in edicion/contenedor edicion/shell/explorer; do cp vidrio/VidrioLiquido.qml vidrio/vidrio.frag.qsb "$d/"; done
echo "Vidrio repartido"
