#!/usr/bin/env bash
# =============================================================================
#  comprobar.sh — Revisa que todo lo instalado funciona
# =============================================================================
#  No instala ni cambia nada: solo mira y te dice qué está bien y qué falta.
#  Úsalo después de instalar y reiniciar:   ./comprobar.sh
# =============================================================================

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/comun.sh
source "$RAIZ/lib/comun.sh"

FALLOS=0
revisar() {
    # Uso: revisar "Nombre" comando-de-comprobación...
    local nombre="$1"; shift
    if "$@" >/dev/null 2>&1; then ok "$nombre"; else error "$nombre"; FALLOS=$((FALLOS + 1)); fi
}

titulo "Gráfica"
if hay_gpu_nvidia; then
    revisar "Driver NVIDIA funcionando (nvidia-smi)" nvidia-smi
else
    saltado "No hay tarjeta NVIDIA (normal en máquina virtual)"
fi

titulo "Programación"
revisar "Git"                existe_comando git
revisar "Python 3"           existe_comando python3
revisar "Node.js"            existe_comando node
revisar "npm"                existe_comando npm
revisar "Visual Studio Code" existe_comando code

titulo "Docker"
revisar "Docker instalado"            existe_comando docker
revisar "Docker funciona sin sudo"    docker info

titulo "IA local"
revisar "Ollama instalado"            existe_comando ollama
revisar "Servicio de Ollama activo"   systemctl is-active --quiet ollama
revisar "PyTorch instalado"           "$HOME/ia/pytorch/bin/python" -c "import torch"
if hay_gpu_nvidia; then
    revisar "PyTorch ve la RTX (CUDA)" "$HOME/ia/pytorch/bin/python" -c "import torch,sys; sys.exit(0 if torch.cuda.is_available() else 1)"
fi

titulo "Claude"
revisar "Claude Desktop"  paquete_instalado claude-desktop
revisar "Claude Code"     existe_comando claude

titulo "Windows y juegos"
revisar "Wine"         existe_comando wine
revisar "Bottles"      flatpak_instalado com.usebottles.bottles
revisar "ProtonUp-Qt"  flatpak_instalado net.davidotek.pupgui2
revisar "Steam"        existe_comando steam

titulo "Apps"
revisar "Flatpak + Flathub" sh -c "flatpak remotes --columns=name | grep -qx flathub"
revisar "Google Chrome"     existe_comando google-chrome-stable
revisar "Firefox"           existe_comando firefox
revisar "LibreOffice"       existe_comando libreoffice
revisar "VLC"               existe_comando vlc

titulo "Interfaz Aurora"
revisar "Auraxia instalada"             test -f /usr/local/share/aurora/auraxia/auraxia.py
# Plasma guarda los valores del tema global en ~/.config/kdedefaults y los quita del archivo
# normal cuando coinciden, así que se mira en los dos sitios.
ajuste_aurora() { grep -qs "$2" "$HOME/.config/$1" "$HOME/.config/kdedefaults/$1"; }
revisar "Iconos Aurora activos"         ajuste_aurora kdeglobals '^Theme=Aurora'
revisar "Ventanas estilo Mac"           ajuste_aurora kwinrc 'AuroraClaro\|AuroraOscuro'
revisar "Esquinas redondeadas"          paquete_instalado kwin-effect-roundcorners
revisar "Dock estilo Mac"               ajuste_aurora plasmarc '^name=Aurora'
revisar "Isla dinámica en marcha"        pgrep -f aurora/isla/isla.py
revisar "Lanzador de apps (tecla Super)"    pgrep -f aurora/apps/apps.py
revisar "Temas Aurora en Preferencias"     test -d /usr/local/share/plasma/look-and-feel/org.aurora.claro
revisar "Iconos de Aurora en todo el sistema (SVG nítidos)" test -e /usr/local/share/icons/Aurora/scalable/apps/org.kde.dolphin.svg
revisar "Menús y ventanas con el estilo Aurora (Kvantum)" sh -c "test -d /usr/share/Kvantum/Aurora && grep -qsE '^widgetStyle=(kvantum|aurora)' $HOME/.config/kdeglobals $HOME/.config/kdedefaults/kdeglobals"
revisar "Textos cortos en los menús («Editar widgets», «Ctrl+V»)" test -f /usr/local/share/locale/es/LC_MESSAGES/.aurora
revisar "«Preguntar a Auraxia» en el clic derecho de archivos" test -f /usr/local/share/kio/servicemenus/aurora-auraxia.desktop
revisar "Iconos de Aurora para el modo oscuro" test -e /usr/local/share/icons/AuroraOscuro/scalable/apps/aurora-files.svg
revisar "Dock dinámico (aurora-dock)"   test -x /usr/local/bin/aurora-dock
revisar "Estilos de iconos (aurora-iconos)"   test -x /usr/local/bin/aurora-iconos
revisar "Ventana Aspecto"   test -f /usr/local/share/aurora/aspecto/Aspecto.qml
revisar "Ajustes de Aurora"  test -f /usr/local/share/aurora/ajustes/Ajustes.qml
revisar "Menú de arranque de Aurora"  test -f /boot/grub/themes/aurora/theme.txt
revisar "Dock con lupa"   test -d /usr/local/share/plasma/plasmoids/org.aurora.dock
revisar "Clic derecho en el escritorio" sh -c 'grep -q "^RightButton;NoModifier=org.kde.contextmenu" ~/.config/plasma-org.kde.plasma.desktop-appletsrc'
revisar "Centro de control"   test -x /usr/local/bin/aurora-control -a -d /usr/local/share/plasma/plasmoids/org.aurora.control
revisar "Cursor del ratón de Aurora" test -e /usr/share/icons/AuroraCursor/cursors/left_ptr
revisar "Vidrio de paneles y menús (aurora-vidrio)" sh -c "aurora-vidrio estado | grep -q 'En uso$' || systemd-detect-virt --vm --quiet"
revisar "WhatsApp (app de Aurora)" test -x /usr/local/bin/aurora-whatsapp
revisar "Mi móvil (scrcpy)" sh -c "command -v scrcpy && command -v adb && test -x /usr/local/bin/aurora-movil"
revisar "KDE Connect" sh -c "command -v kdeconnect-cli"
revisar "Dropbox (app oficial)" sh -c "test -x \"\$HOME/.dropbox-dist/dropboxd\" || test -x /usr/local/bin/aurora-dropbox"
revisar "Encendido Aurora"              sh -c "readlink -f /usr/share/plymouth/themes/default.plymouth | grep -q aurora"
revisar "Inicio de sesión Aurora"       test -f /etc/sddm.conf.d/zz-aurora.conf
revisar "Pantalla de carga Aurora"      ajuste_aurora ksplashrc org.aurora.desktop
revisar "Modo claro/oscuro automático"  systemctl --user is-enabled --quiet aurora-tema.timer
revisar "Fondo dinámico (cambia con la hora)" systemctl --user is-enabled --quiet aurora-fondo.timer
revisar "Indicador de volumen y brillo"  test -f /usr/local/share/aurora/isla/indicador.py
revisar "Estilo común de Aurora (cristal)" test -f /usr/local/share/aurora/comun/Aurora/qmldir
revisar "Reloj de Aurora al bloquear"   test -f /usr/local/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/RelojAurora.qml
revisar "Dictado por voz (Super+D)"      sh -c "test -x /usr/local/bin/aurora-dictado && /usr/local/share/aurora/venv/bin/python3 -c 'import faster_whisper'"
revisar "Atajo Super+D va al dictado"   sh -c "busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel shortcutKeys as 4 aurora-dictado.desktop _launch '' '' | grep -q ' 268435524'"
revisar "Atajo Super+Mayús+D va a las órdenes" sh -c "busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel shortcutKeys as 4 aurora-ordenes.desktop _launch '' '' | grep -q ' 301989956'"
revisar "Oye Auraxia (responde a su nombre)" sh -c "test -x /usr/local/bin/aurora-oyente && test -f /usr/local/share/aurora/oyente/modelos/auraxia.onnx"
revisar "Teclado virtual (dictado y control)" systemctl is-active --quiet aurora-ydotoold.service
revisar "Captura inteligente (Super+Shift+S)" sh -c "test -x /usr/local/bin/aurora-captura && command -v tesseract"
revisar "Auraxia: control del PC"       test -f /usr/local/share/aurora/auraxia/control.py
revisar "Modelo de IA de Auraxia (Qwen 3.5)" sh -c "ollama list 2>/dev/null | grep -q '^qwen3.5'"
revisar "Vigilante de memoria (no se congela)" systemctl is-active --quiet earlyoom
revisar "Modo juego (GameMode + MangoHud)" sh -c "command -v gamemoderun && command -v mangohud && test -x /usr/local/bin/aurora-juego"
revisar "Modos examen, cine y concentración" sh -c "test -x /usr/local/bin/aurora-modo && test -f /usr/local/share/aurora/modos/Velo.qml && sudo -n -l /usr/local/bin/aurora-modo-webs >/dev/null 2>&1"
revisar "OBS Studio (graba con la gráfica)" sh -c "flatpak info com.obsproject.Studio >/dev/null 2>&1"
revisar "Abrir .exe con doble clic"     sh -c "xdg-mime query default application/x-ms-dos-executable | grep -q aurora-exe"

titulo "VPS"
revisar "Cliente SSH"  existe_comando ssh
revisar "Llave SSH"    test -f "$HOME/.ssh/id_ed25519.pub"

echo
if (( FALLOS == 0 )); then
    ok "Todo correcto."
else
    aviso "$FALLOS comprobaciones fallidas. Si te saltaste algo a propósito, es normal."
    info  "Para reinstalar una parte:  ./instalar.sh --solo <módulo>   (ver ./instalar.sh --lista)"
fi
