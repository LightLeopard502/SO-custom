#!/usr/bin/env bash
# DESCRIPCIÓN: Aspecto Aurora: barra superior, dock, ventanas estilo Mac, modo claro/oscuro, Auraxia, widgets, atajos y .exe
# =============================================================================
#  Módulo 90 — Interfaz «Aurora»
# =============================================================================
#  Lo que hace (todo se puede deshacer, se guarda copia de tu configuración):
#   - Fondo aurora boreal (versión de día y de noche).
#   - Colores Aurora claro/oscuro, que cambian solos según la hora.
#   - Ventanas con los 3 botones de colores a la izquierda (como en Mac).
#   - Barra superior estilo Mac (menú de la app activa, iconos, hora).
#   - Dock flotante abajo con iconos propios.
#   - Auraxia: la IA del sistema (Super + A). Buscador con 4 pestañas (Super + Espacio).
#   - Widgets: IA local, Servidores (VPS), Proyectos (Git), notas y temporizador.
#   - Atajos de Windows y Mac (Super+E, Super+V, Ctrl+Shift+Esc, Super+Shift+S...).
#   - Abrir programas de Windows (.exe / .msi) con doble clic.
#
#  Necesita KDE Plasma 6 (Kubuntu 25.04 o posterior; recomendado 26.04 LTS).
#  Para volver a como estaba: ~/.local/share/aurora/copias/<fecha>/restaurar.sh
# =============================================================================

AURORA_SRC="$RAIZ/interfaz"
AURORA_DST="/usr/local/share/aurora"

# --- Ayudantes del módulo --------------------------------------------------------
# Copia una carpeta del proyecto a una ruta del sistema (reemplazando la versión anterior)
_aurora_copiar_dir() {
    local origen="$1" destino="$2"
    ejecutar sudo rm -rf "$destino"
    ejecutar sudo install -d -m 0755 "$(dirname "$destino")"
    ejecutar sudo cp -r "$origen" "$destino"
    ejecutar sudo chmod -R a+rX "$destino"
}

# Estilo de las ventanas (menús, botones, casillas, pestañas, explorador y diálogos):
# tema «Aurora» para Kvantum (claro = Aurora, oscuro = AuroraDark, todo vectorial),
# textos cortos en los menús, «Preguntar a Auraxia» en el clic derecho y carpetas azules.
_aurora_estilo_ventanas() {
    info "Menús y ventanas con el estilo de Aurora..."
    local t
    for t in Aurora AuroraDark AuroraEscritorio AuroraEscritorioDark AuroraArchivos AuroraArchivosDark; do
        # Kvantum solo busca sus temas en /usr/share/Kvantum (o en la carpeta de cada usuario)
        _aurora_copiar_dir "$AURORA_SRC/kvantum/$t" "/usr/share/Kvantum/$t"
    done
    # Los menús son de cristal: translúcidos y KWin desenfoca lo de detrás. En una máquina virtual
    # no hay desenfoque (va sin gráfica), así que ahí los menús van macizos para que se lean bien.
    if systemd-detect-virt --vm --quiet 2>/dev/null; then
        ejecutar sudo sed -i -e 's/fill="#f9f8fe" fill-opacity="0.76"/fill="#f9f8fe" fill-opacity="1"/g' \
            -e 's/fill="#22213a" fill-opacity="0.78"/fill="#22213a" fill-opacity="1"/g' /usr/share/Kvantum/Aurora*/*.svg
    fi
    _aurora_estilo_propio
    ejecutar sudo install -d -m 0755 /usr/local/share/kio/servicemenus
    ejecutar sudo install -m 0644 "$AURORA_SRC"/servicemenus/*.desktop /usr/local/share/kio/servicemenus/
    # textos cortos («Editar widgets», «Pegar», «Ctrl+V»...): copia aparte, no toca los de Kubuntu
    ejecutar sudo /usr/local/bin/aurora-textos || aviso "No se pudieron acortar los textos de los menús."
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "crear /etc/apt/apt.conf.d/99-aurora-textos (rehace los textos cortos tras cada actualización)"
    else
        printf '%s\n' '// Aurora: tras actualizar Kubuntu, vuelve a poner los textos cortos de los menús' \
            'DPkg::Post-Invoke { "if [ -x /usr/local/bin/aurora-textos ]; then /usr/local/bin/aurora-textos >/dev/null 2>&1 || true; fi"; };' \
            | sudo tee /etc/apt/apt.conf.d/99-aurora-textos >/dev/null
    fi
}

# Estilo «aurora» (interfaz/estilo): es Kvantum tal cual, más los AVISOS de confirmación como en
# las maquetas (tarjeta de cristal sin barra de título ni icono, título en negrita y botones en
# pastilla con el peligroso en rojo suave). Se compila aquí para que encaje con el Qt del sistema.
# Si no se puede compilar, se sigue usando Kvantum sin más (los temas globales vuelven a kvantum).
_aurora_estilo_propio() {
    local arq dir b
    arq="$(dpkg-architecture -qDEB_HOST_MULTIARCH 2>/dev/null || echo x86_64-linux-gnu)"
    dir="/usr/lib/$arq/qt6/plugins/styles"
    instalar_apt qt6-base-dev libkf6windowsystem-dev cmake g++ make
    instalar_apt libkf6kio-dev      # solo para la vista rápida (espacio) del explorador
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "compilar $AURORA_SRC/estilo e instalarlo en $dir/libaurora.so"; return 0
    fi
    info "Preparando los avisos de cristal..."
    b="$(mktemp -d)"
    if cmake -S "$AURORA_SRC/estilo" -B "$b" -DCMAKE_BUILD_TYPE=Release >>"${REGISTRO:-/dev/null}" 2>&1 && \
       cmake --build "$b" --target aurora -j"$(nproc)" >>"${REGISTRO:-/dev/null}" 2>&1 && [[ -f "$b/libaurora.so" ]]; then
        ejecutar sudo install -D -m 0644 "$b/libaurora.so" "$dir/libaurora.so"
        ok "Avisos de cristal listos"
        # la tecla espacio del explorador, aparte: si fallara, lo demás funciona igual
        if cmake --build "$b" --target auroravista >>"${REGISTRO:-/dev/null}" 2>&1 && [[ -f "$b/libauroravista.so" ]]; then
            ejecutar sudo install -D -m 0644 "$b/libauroravista.so" "${dir%/styles}/aurora/libauroravista.so"
            ok "Vista rápida lista: selecciona un archivo y pulsa espacio"
        else
            aviso "No se pudo preparar la vista rápida del explorador."
        fi
    else
        aviso "No se pudieron preparar los avisos de cristal; se queda el estilo Kvantum."
    fi
    rm -rf "$b"
    # Pide confirmación antes de mandar algo a la papelera (con el aviso de cristal)
    _kw --file kiorc --group Confirmations --key ConfirmTrash true
}

# Grabar la pantalla (Super+Mayús+S › Vídeo): «aurora-emisor» le pide a KWin la imagen de la zona elegida
# y GStreamer la guarda con el sonido. Si no se puede preparar, la captura de fotos sigue igual.
_aurora_grabar_pantalla() {
    local b
    instalar_apt plasma-wayland-protocols libwayland-dev libwayland-bin cmake gcc make \
                 gstreamer1.0-tools gstreamer1.0-pipewire gstreamer1.0-plugins-base gstreamer1.0-plugins-good \
                 gstreamer1.0-plugins-bad gstreamer1.0-plugins-ugly gstreamer1.0-libav ffmpeg
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "compilar $AURORA_SRC/captura e instalarlo en /usr/local/bin/aurora-emisor"; return 0
    fi
    b="$(mktemp -d)"
    if cmake -S "$AURORA_SRC/captura" -B "$b" -DCMAKE_BUILD_TYPE=Release >>"${REGISTRO:-/dev/null}" 2>&1 && \
       cmake --build "$b" >>"${REGISTRO:-/dev/null}" 2>&1 && [[ -f "$b/aurora-emisor" ]]; then
        ejecutar sudo install -m 0755 "$b/aurora-emisor" /usr/local/bin/aurora-emisor
        ok "Grabar la pantalla listo: Super+Mayús+S y «Vídeo»"
    else
        aviso "No se pudo preparar la grabación de pantalla (las capturas funcionan igual)."
    fi
    rm -rf "$b"
}

# Vidrio de Aurora: el desenfoque de KWin con el canto doblado como una lente, para paneles, avisos y
# bocadillos. Se compila contra el KWin del equipo y se rehace cuando se actualiza. Si no se puede, se
# queda el desenfoque normal. El dock y los widgets llevan el suyo (VidrioLiquido.qml), sin compilar nada.
_aurora_vidrio() {
    info "Vidrio de paneles, avisos y menús..."
    instalar_apt kwin-dev extra-cmake-modules libkdecorations3-dev libkf6config-dev libkf6coreaddons-dev \
                 qt6-base-dev libepoxy-dev libxcb-composite0-dev libxcb-randr0-dev libxcb-shm0-dev libxcb-res0-dev \
                 libxcb-sync-dev libxcb-damage0-dev libxcb-xfixes0-dev cmake g++ make
    ejecutar sudo rm -rf /usr/local/share/aurora/vidrio-kwin
    ejecutar sudo install -d -m 0755 /usr/local/share/aurora/vidrio-kwin
    ejecutar sudo cp -r "$AURORA_SRC/vidrio/kwin/." /usr/local/share/aurora/vidrio-kwin/
    ejecutar sudo chmod -R a+rX /usr/local/share/aurora/vidrio-kwin
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "compilar el vidrio con aurora-vidrio y crear /etc/apt/apt.conf.d/99-aurora-vidrio"; return 0
    fi
    printf '%s\n' '// Aurora: tras actualizar KWin, rehace el vidrio de los paneles para la versión nueva' \
        'DPkg::Post-Invoke { "if [ -x /usr/local/bin/aurora-vidrio ]; then /usr/local/bin/aurora-vidrio instalar >/dev/null 2>&1 || true; fi"; };' \
        | sudo tee /etc/apt/apt.conf.d/99-aurora-vidrio >/dev/null
    mkdir -p "$HOME/.config/autostart"
    cp "$AURORA_SRC/aplicaciones/aurora-vidrio.desktop" "$HOME/.config/autostart/aurora-vidrio.desktop"
    if sudo /usr/local/bin/aurora-vidrio instalar 2>>"${REGISTRO:-/dev/null}" && /usr/local/bin/aurora-vidrio activar; then
        ok "Vidrio listo"
    else
        /usr/local/bin/aurora-vidrio normal
        aviso "No se pudo preparar el vidrio de los paneles; se queda el desenfoque normal."
    fi
}

# ¿Está el estilo «aurora»? (si no, se usa kvantum directamente)
_aurora_hay_estilo() {
    compgen -G "/usr/lib/*/qt6/plugins/styles/libaurora.so" >/dev/null || [[ "${MODO_SIMULAR:-0}" == "1" ]]
}

# Iconos de la barra (wifi, sonido, notificaciones, portapapeles...) finos y del color del texto,
# como en el Mac: Papirus los trae en gris claro (pensados para barras oscuras) y en una barra clara
# se ven apagados. Para cada uno que exista también en Brisa, Aurora usa el de Brisa, que Plasma
# pinta del color del texto (oscuro en modo claro, claro en modo oscuro).
_aurora_iconos_barra() {
    local dst=/usr/local/share/icons/Aurora papirus=/usr/share/icons/Papirus brisa=/usr/share/icons/breeze
    [[ -d "$papirus" && -d "$brisa" ]] || return 0
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "enlazar los iconos de la barra de Brisa en $dst/*/panel"; return 0
    fi
    local t n f nombre b
    for t in 16 22 24; do
        sudo install -d -m 0755 "$dst/${t}x${t}/panel"
        for f in "$papirus/${t}x${t}/panel/"*.svg; do
            [[ -e "$f" ]] || continue
            nombre="$(basename "$f")"
            for b in "$brisa/status/$t/$nombre" "$brisa/actions/$t/$nombre" "$brisa/status/22/$nombre" "$brisa/actions/22/$nombre" "$brisa/actions/24/$nombre"; do
                if [[ -f "$b" ]]; then sudo ln -sfn "$b" "$dst/${t}x${t}/panel/$nombre"; break; fi
            done
        done
        # y los iconos «-symbolic» de estado (portapapeles, wifi, sonido...) también de Brisa
        for f in "$brisa/status/$t/"*-symbolic.svg; do
            [[ -e "$f" && ! -e "$dst/${t}x${t}/panel/$(basename "$f")" ]] && sudo ln -sfn "$f" "$dst/${t}x${t}/panel/$(basename "$f")"
        done
        n="$(find "$dst/${t}x${t}/panel" -type l | wc -l)"
    done
    if ! grep -q "22x22/panel" "$dst/index.theme"; then
        sudo sed -i 's|^Directories=\(.*\)$|Directories=\1,16x16/panel,22x22/panel,24x24/panel|' "$dst/index.theme"
        printf '\n[16x16/panel]\nSize=16\nContext=Status\nType=Fixed\n\n[22x22/panel]\nSize=22\nContext=Status\nType=Fixed\n\n[24x24/panel]\nSize=24\nContext=Status\nType=Fixed\n' \
            | sudo tee -a "$dst/index.theme" >/dev/null
    fi
    ok "Iconos de la barra: finos y del color del texto ($n)"
}

# kwriteconfig6 con el modo simulación respetado
_kw() { ejecutar kwriteconfig6 "$@"; }

# Busca el .desktop de una app entre varios nombres posibles. Escribe el nombre encontrado.
_aurora_buscar_app() {
    local nombre dir
    local dirs=("$HOME/.local/share/applications" /usr/local/share/applications /usr/share/applications
                /var/lib/snapd/desktop/applications /var/lib/flatpak/exports/share/applications)
    for nombre in "$@"; do
        for dir in "${dirs[@]}"; do
            # admite comodines (por ejemplo *claude*)
            local f
            for f in "$dir"/$nombre; do
                if [[ -f "$f" ]] && { [[ "$nombre" == aurora-* ]] || ! grep -q "^NoDisplay=true" "$f"; }; then
                    basename "$f"
                    return 0
                fi
            done
        done
    done
    return 1
}

# Devuelve la ruta real (no la copia del usuario) de un .desktop
_aurora_ruta_app() {
    local dir
    for dir in /usr/local/share/applications /usr/share/applications /var/lib/snapd/desktop/applications \
               /var/lib/flatpak/exports/share/applications "$HOME/.local/share/applications"; do
        [[ -f "$dir/$1" ]] && { echo "$dir/$1"; return 0; }
    done
    return 1
}

# Pone el icono de Aurora a una app (con una copia de su lanzador en tu carpeta personal)
_aurora_icono_app() {
    local desktop="$1" icono="$2" origen destino="$HOME/.local/share/applications/$1"
    origen="$(_aurora_ruta_app "$desktop")" || return 0
    [[ "$origen" == "$destino" ]] && grep -q "^Icon=$icono$" "$destino" && return 0
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "copiar $origen a $destino con Icon=$icono"
        return 0
    fi
    mkdir -p "$HOME/.local/share/applications"
    sed "s|^Icon=.*|Icon=$icono|" "$origen" >"$destino.tmp" && mv "$destino.tmp" "$destino"
}

# Esquinas redondeadas para todas las ventanas (efecto de KWin «Rounded Corners»)
_aurora_esquinas_redondas() {
    local ppa="ppa:matinlotfali/kde-rounded-corners" paquetes=(kwin-effect-roundcorners)
    # Si el PC usa la sesión X11 (no la normal de Kubuntu 26.04), también la versión X11
    paquete_instalado kwin-x11 && paquetes+=(kwin-effect-roundcorners-x11)
    if paquete_instalado kwin-effect-roundcorners; then
        ok "Esquinas redondeadas ya instaladas"
    else
        info "Esquinas redondeadas en todas las ventanas (efecto Rounded Corners)..."
        if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
            ejecutar sudo add-apt-repository -y "$ppa"
            ejecutar sudo apt-get install -y "${paquetes[@]}"
        elif ! existe_comando add-apt-repository && ! instalar_apt software-properties-common; then
            aviso "No se pudieron poner las esquinas redondeadas (falta add-apt-repository)."
            return 0
        elif sudo add-apt-repository -y "$ppa" >/dev/null 2>&1 \
             && sudo apt-get update -qq >/dev/null 2>&1 \
             && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${paquetes[@]}" >/dev/null 2>&1; then
            ok "Esquinas redondeadas instaladas"
        else
            aviso "Las esquinas redondeadas no están disponibles todavía para tu versión de Kubuntu."
            aviso "Las ventanas de KDE seguirán con la parte de arriba redondeada."
            sudo add-apt-repository -y --remove "$ppa" >/dev/null 2>&1 || true
            return 0
        fi
    fi
    # Radio tipo Mac (forma «squircle», como Apple). Sin el borde que dibuja el efecto (grosor 0): pinta
    # opaco cualquier píxel que toque el borde de la ventana y, en las que son transparentes por fuera
    # (la isla, los avisos, los diálogos de cristal), salían rayas negras a los lados.
    _kw --file kwinrc --group Plugins --key kwin4_effect_shapecornersEnabled true
    _kw --file kwinrc --group Round-Corners --key Size 12
    _kw --file kwinrc --group Round-Corners --key InactiveCornerRadius 12
    _kw --file kwinrc --group Round-Corners --key UseSquircleShape true
    _kw --file kwinrc --group Round-Corners --key DisableRoundMaximize true
    _kw --file kwinrc --group Round-Corners --key DisableRoundFullScreen true
    _kw --file kwinrc --group Round-Corners --key OutlineThickness 0
    _kw --file kwinrc --group Round-Corners --key InactiveOutlineThickness 0
    _kw --file kwinrc --group Round-Corners --key SecondOutlineThickness 0
    _kw --file kwinrc --group Round-Corners --key InactiveSecondOutlineThickness 0
}

# Encendido (Plymouth), inicio de sesión (SDDM) y pantalla de carga de Plasma con el estilo Aurora
_aurora_arranque() {
    local src="$AURORA_SRC/arranque" claro=8 oscuro=20 nombre
    if [[ -f "$HOME/.config/aurora/tema.conf" ]]; then
        claro="$(sed -n 's/^CLARO_DESDE=\([0-9]*\).*/\1/p' "$HOME/.config/aurora/tema.conf")"; claro="${claro:-8}"
        oscuro="$(sed -n 's/^OSCURO_DESDE=\([0-9]*\).*/\1/p' "$HOME/.config/aurora/tema.conf")"; oscuro="${oscuro:-20}"
    fi

    # --- Encendido (Plymouth)
    info "Pantalla de encendido de Aurora..."
    instalar_apt plymouth plymouth-label
    _aurora_copiar_dir "$src/plymouth/aurora" /usr/share/plymouth/themes/aurora
    _aurora_copiar_dir "$src/plymouth/aurora-texto" /usr/share/plymouth/themes/aurora-texto
    ejecutar sudo update-alternatives --quiet --install /usr/share/plymouth/themes/default.plymouth default.plymouth \
        /usr/share/plymouth/themes/aurora/aurora.plymouth 200
    ejecutar sudo update-alternatives --quiet --set default.plymouth /usr/share/plymouth/themes/aurora/aurora.plymouth
    # Versión en modo texto (cuando la pantalla aún no tiene modo gráfico, p. ej. en algunas VM)
    ejecutar sudo update-alternatives --quiet --install /usr/share/plymouth/themes/text.plymouth text.plymouth \
        /usr/share/plymouth/themes/aurora-texto/aurora-texto.plymouth 200
    ejecutar sudo update-alternatives --quiet --set text.plymouth /usr/share/plymouth/themes/aurora-texto/aurora-texto.plymouth
    if existe_comando update-initramfs; then
        info "Preparando el arranque (tarda alrededor de un minuto)..."
        ejecutar sudo update-initramfs -u >/dev/null 2>&1 || aviso "No se pudo actualizar el arranque; se verá el de antes hasta la próxima actualización."
    fi

    # --- Menú de arranque (GRUB): tema de Aurora a la resolución de tu pantalla y nombres en español
    #     (Aurora, Windows, Opciones avanzadas, Ajustes de la BIOS). Windows no se toca, solo su nombre.
    if [[ -f /boot/grub/grub.cfg ]] && existe_comando update-grub; then
        info "Menú de arranque de Aurora..."
        instalar_apt grub-common fonts-inter
        _aurora_copiar_dir "$src/grub" "$AURORA_DST/arranque/grub"
        ejecutar sudo install -m 0755 "$src/grub/aurora-grub" /usr/local/bin/aurora-grub
        ejecutar sudo /usr/local/bin/aurora-grub instalar \
            || aviso "No se pudo poner el menú de arranque de Aurora; se queda el de antes."
        # al arrancar revisa que el tema sea de la resolución con la que arranca de verdad el PC
        ejecutar sudo install -m 0644 "$src/grub/aurora-grub.service" /etc/systemd/system/aurora-grub.service
        ejecutar sudo systemctl daemon-reload
        ejecutar sudo systemctl enable aurora-grub.service >/dev/null 2>&1 || true
    else
        saltado "Menú de arranque: este equipo no arranca con GRUB"
    fi

    # --- Inicio de sesión (SDDM)
    if [[ -d /usr/share/sddm ]] || paquete_instalado sddm; then
        info "Pantalla de inicio de sesión de Aurora..."
        _aurora_copiar_dir "$src/sddm/aurora" /usr/share/sddm/themes/aurora
        ejecutar sudo sed -i -e "s/^claroDesde=.*/claroDesde=$claro/" -e "s/^oscuroDesde=.*/oscuroDesde=$oscuro/" \
            /usr/share/sddm/themes/aurora/theme.conf
        ejecutar sudo install -d -m 0755 /etc/sddm.conf.d
        if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
            ejecutar "escribir /etc/sddm.conf.d/zz-aurora.conf con [Theme] Current=aurora"
        else
            printf '[Theme]\nCurrent=aurora\nCursorTheme=AuroraCursor\n' | sudo tee /etc/sddm.conf.d/zz-aurora.conf >/dev/null
        fi
        # tu foto (si pones una en Ajustes → Usuarios) sale en el círculo; si no, tu inicial
    else
        saltado "Inicio de sesión: este sistema no usa SDDM"
    fi

    # --- Pantalla de carga al entrar (KSplash), con tu nombre
    local usuario="${USER:-$(id -un)}"
    nombre="$(getent passwd "$usuario" | cut -d: -f5 | cut -d, -f1 | awk '{print $1, $2}' | sed 's/ *$//')"
    [[ -n "$nombre" ]] || nombre="${usuario^}"
    local destino="$HOME/.local/share/plasma/look-and-feel/org.aurora.desktop"
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "copiar la pantalla de carga a $destino (saludo: Hola, $nombre)"
    else
        rm -rf "$destino"; mkdir -p "$(dirname "$destino")"
        cp -r "$src/pantalla-carga/org.aurora.desktop" "$destino"
        sed -i -e "s/__NOMBRE__/${nombre//\//}/" -e "s/__CLARO__/$claro/" -e "s/__OSCURO__/$oscuro/" \
            "$destino/contents/splash/Splash.qml"
    fi
    _kw --file ksplashrc --group KSplash --key Engine "KSplashQML"
    _kw --file ksplashrc --group KSplash --key Theme "org.aurora.desktop"
}

# Copia de seguridad de la configuración del escritorio, con un script para restaurarla
_aurora_copia_seguridad() {
    local copia
    copia="$HOME/.local/share/aurora/copias/$(date +%Y%m%d-%H%M%S)"
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "copia de tu configuración de Plasma en $copia"
        return 0
    fi
    mkdir -p "$copia"
    local f
    for f in kdeglobals kwinrc plasma-org.kde.plasma.desktop-appletsrc plasmashellrc kglobalshortcutsrc \
             mimeapps.list kscreenlockerrc dolphinrc klipperrc plasmarc plasmaparc ksplashrc kcminputrc; do
        [[ -f "$HOME/.config/$f" ]] && cp -a "$HOME/.config/$f" "$copia/"
    done
    cat >"$copia/restaurar.sh" <<'FIN'
#!/usr/bin/env bash
# Vuelve a dejar el escritorio como estaba antes de instalar Aurora.
cd "$(dirname "$0")" || exit 1
systemctl --user disable --now aurora-tema.timer 2>/dev/null
systemctl --user disable --now aurora-fondo.timer 2>/dev/null
sudo rm -f /etc/apt/apt.conf.d/99-aurora-bloqueo; sudo /usr/local/bin/aurora-bloqueo quitar 2>/dev/null
kwriteconfig6 --file plasmarc --group OSD --key Enabled true
sudo systemctl disable --now aurora-ydotoold.service 2>/dev/null; aurora-dictado salir 2>/dev/null
rm -f "$HOME/.config/autostart/aurora-isla.desktop"; aurora-isla salir 2>/dev/null
rm -f "$HOME/.config/autostart/aurora-apps-inicio.desktop"; aurora-apps salir 2>/dev/null
rm -f "$HOME/.config/autostart/aurora-whatsapp.desktop"
rm -f "$HOME/.config/autostart/aurora-atajos.desktop"
aurora-cristal 50 2>/dev/null
aurora-captura parar 2>/dev/null
aurora-barra normal 2>/dev/null
kwriteconfig6 --file kwinrc --group Plugins --key aurora_todasEnabled false
rm -f "$HOME/.config/autostart/aurora-vidrio.desktop"; aurora-vidrio normal 2>/dev/null
sudo rm -f /etc/apt/apt.conf.d/99-aurora-vidrio; sudo /usr/local/bin/aurora-vidrio quitar 2>/dev/null
aurora-modo fin 2>/dev/null; rm -f "$HOME/.config/autostart/aurora-modo-restaurar.desktop"; sudo rm -f /etc/sudoers.d/aurora-modo
rm -f "$HOME/.config/autostart/aurora-lugares.desktop"
sudo rm -f /etc/apt/apt.conf.d/99-aurora-textos; sudo /usr/local/bin/aurora-textos quitar 2>/dev/null
sudo rm -f /usr/local/share/kio/servicemenus/aurora-auraxia.desktop
rm -f "$HOME/.config/fontconfig/conf.d/90-aurora-nitido.conf"
[[ -f plasmaparc ]] || rm -f "$HOME/.config/plasmaparc"
[[ -f ksplashrc ]] || rm -f "$HOME/.config/ksplashrc"
[[ -f kcminputrc ]] || kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme breeze_cursors
# arranque e inicio de sesión de antes (pide tu contraseña)
sudo rm -f /etc/sddm.conf.d/zz-aurora.conf
[ -x /usr/local/bin/aurora-grub ] && sudo /usr/local/bin/aurora-grub quitar
sudo update-alternatives --auto default.plymouth 2>/dev/null; sudo update-alternatives --auto text.plymouth 2>/dev/null
sudo update-initramfs -u >/dev/null 2>&1
for f in *; do [[ "$f" == restaurar.sh ]] || cp -a "$f" "$HOME/.config/$f"; done
echo "Listo. Cierra sesión y vuelve a entrar para ver el escritorio anterior."
FIN
    chmod +x "$copia/restaurar.sh"
    ok "Copia de tu configuración actual: $copia (para deshacer: ejecuta restaurar.sh)"
}

# --- Módulo -------------------------------------------------------------------------
modulo_interfaz() {
    titulo "Interfaz Aurora"

    # 0) ¿Plasma 6?
    local version_plasma
    # Versión del paquete (p. ej. «4:6.6.4-0ubuntu1» -> 6). No necesita pantalla, funciona también por SSH.
    version_plasma="$(dpkg-query -W -f='${Version}' plasma-workspace 2>/dev/null | sed 's/^[0-9]*://' | cut -d. -f1 || true)"
    if [[ -z "$version_plasma" ]]; then
        if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
            aviso "No se encuentra KDE Plasma (en simulación se sigue igualmente)."
        else
            aviso "No se encuentra KDE Plasma. La interfaz Aurora necesita Kubuntu (KDE Plasma 6)."
            saltado "Interfaz Aurora"
            return 0
        fi
    elif (( version_plasma < 6 )); then
        aviso "Tienes KDE Plasma $version_plasma. Aurora necesita Plasma 6 (Kubuntu 25.04 o posterior; recomendado 26.04 LTS)."
        saltado "Interfaz Aurora"
        return 0
    fi

    if ! preguntar "¿Aplicar el aspecto Aurora? (se guarda copia de tu escritorio actual para poder volver)" s; then
        saltado "Interfaz Aurora"
        return 0
    fi

    # 1) Paquetes necesarios
    instalar_apt fonts-inter fonts-jetbrains-mono papirus-icon-theme kwin-style-aurorae \
                 python3-pyqt6 python3-venv kdialog libnotify-bin xdg-utils git fonts-noto-color-emoji \
                 python3-pyqt6.qtqml python3-pyqt6.qtquick qml6-module-org-kde-layershell \
                 qml6-module-qtquick-shapes playerctl pulseaudio-utils xdg-user-dirs \
                 pipewire-bin upower wl-clipboard python3-icalendar python3-dateutil python3-jeepney \
                 python3-pil python3-numpy dbus-bin qml6-module-qtcore qml6-module-qtquick-effects \
                 ydotool tesseract-ocr tesseract-ocr-spa tesseract-ocr-eng \
                 python3-pyqt6.qtsvg qml6-module-qtquick-controls qml6-module-qtquick-dialogs qml6-module-qtmultimedia \
                 qml6-module-qtquick-layouts qml6-module-qt-labs-folderlistmodel qml6-module-org-kde-pipewire qt6-style-kvantum qt6-l10n-tools \
                 python3-pygments \
                 poppler-utils xclip python3-docx python3-openpyxl

    # 2) Archivos de Aurora en el sistema (para todos los usuarios del PC)
    info "Copiando temas, iconos, fondo, widgets y Auraxia..."
    ejecutar sudo install -d -m 0755 "$AURORA_DST" /usr/local/bin /usr/local/share/applications \
        /usr/local/share/color-schemes /usr/local/share/aurorae/themes /usr/local/share/icons \
        /usr/local/share/wallpapers /usr/local/share/plasma/plasmoids /usr/local/share/plasma/desktoptheme
    _aurora_copiar_dir "$AURORA_SRC/auraxia" "$AURORA_DST/auraxia"
    _aurora_copiar_dir "$AURORA_SRC/isla" "$AURORA_DST/isla"
    _aurora_copiar_dir "$AURORA_SRC/movil" "$AURORA_DST/movil"
    _aurora_copiar_dir "$AURORA_SRC/contrasenas" "$AURORA_DST/contrasenas"
    _aurora_copiar_dir "$AURORA_SRC/apps" "$AURORA_DST/apps"
    _aurora_copiar_dir "$AURORA_SRC/aspecto" "$AURORA_DST/aspecto"
    _aurora_copiar_dir "$AURORA_SRC/ajustes" "$AURORA_DST/ajustes"
    _aurora_copiar_dir "$AURORA_SRC/dictado" "$AURORA_DST/dictado"
    # «Oye Auraxia»: el detector de su nombre (modelos pequeños, sin internet) y el «tin»
    _aurora_copiar_dir "$AURORA_SRC/oyente" "$AURORA_DST/oyente"
    _aurora_copiar_dir "$AURORA_SRC/captura" "$AURORA_DST/captura"
    # generador de imágenes en local (aurora-imagen; el motor ComfyUI lo instala el módulo «ia»)
    _aurora_copiar_dir "$AURORA_SRC/imagenes" "$AURORA_DST/imagenes"
    # traductor (Super+T) y subtítulos en directo (Super+Mayús+T); los modelos los baja _aurora_traductor
    _aurora_copiar_dir "$AURORA_SRC/traductor" "$AURORA_DST/traductor"
    # vista rápida del explorador (espacio) y escribir con Auraxia en cualquier app (Super+Mayús+E)
    _aurora_copiar_dir "$AURORA_SRC/vista" "$AURORA_DST/vista"
    _aurora_copiar_dir "$AURORA_SRC/redactar" "$AURORA_DST/redactar"
    # permisos por app (Ajustes › Privacidad y la isla) y automatizaciones con tus palabras
    _aurora_copiar_dir "$AURORA_SRC/permisos" "$AURORA_DST/permisos"
    _aurora_copiar_dir "$AURORA_SRC/automatizaciones" "$AURORA_DST/automatizaciones"
    # modos examen, cine y concentración (aurora-modo): el telón del cine y el fondo de la concentración
    _aurora_copiar_dir "$AURORA_SRC/modos" "$AURORA_DST/modos"
    # estilo común (cristal, colores, interruptores, deslizadores) que usan todas las ventanas de Aurora
    _aurora_copiar_dir "$AURORA_SRC/comun" "$AURORA_DST/comun"
    # letra Sora (títulos y reloj; licencia libre OFL) para todo el sistema
    _aurora_copiar_dir "$AURORA_SRC/fuentes" /usr/local/share/fonts/aurora
    ejecutar sudo fc-cache -f /usr/local/share/fonts/aurora >/dev/null 2>&1 || true
    _aurora_copiar_dir "$AURORA_SRC/bloqueo" "$AURORA_DST/bloqueo"
    _aurora_copiar_dir "$AURORA_SRC/edicion" "$AURORA_DST/edicion"
    # fondo dinámico: el paisaje de Aurora en 8 momentos del día (aurora-fondo los va mezclando)
    _aurora_copiar_dir "$AURORA_SRC/fondos/dinamico" "$AURORA_DST/fondo-dinamico"
    # Iconos vectoriales (SVG): nítidos a cualquier tamaño. «AuroraOscuro» = placas oscuras para el modo oscuro
    _aurora_copiar_dir "$AURORA_SRC/iconos/Aurora" /usr/local/share/icons/Aurora
    _aurora_copiar_dir "$AURORA_SRC/iconos/AuroraOscuro" /usr/local/share/icons/AuroraOscuro
    # Cursor del ratón de Aurora (estilo Mac, nítido en 2K/4K). Va en /usr/share/icons porque es
    # donde lo buscan todos (también la pantalla de inicio de sesión y las apps GTK/Flatpak)
    _aurora_copiar_dir "$AURORA_SRC/cursores/AuroraCursor" /usr/share/icons/AuroraCursor
    _aurora_copiar_dir "$AURORA_SRC/fondos/Aurora" /usr/local/share/wallpapers/Aurora
    _aurora_copiar_dir "$AURORA_SRC/ventanas/AuroraClaro" /usr/local/share/aurorae/themes/AuroraClaro
    _aurora_copiar_dir "$AURORA_SRC/ventanas/AuroraOscuro" /usr/local/share/aurorae/themes/AuroraOscuro
    # efecto de ventanas, Alt+Tab, colocar desde la isla y el hueco de cristal
    local pieza
    for pieza in effects/aurora_ventanas effects/aurora_todas scripts/aurora_colocar tabbox/aurora outline/aurora; do
        _aurora_copiar_dir "$AURORA_SRC/kwin/$pieza" "/usr/local/share/kwin/$pieza"
    done
    _aurora_copiar_dir "$AURORA_SRC/plasma-tema/Aurora" /usr/local/share/plasma/desktoptheme/Aurora
    local w
    for w in "$AURORA_SRC"/widgets/*/; do
        _aurora_copiar_dir "${w%/}" "/usr/local/share/plasma/plasmoids/$(basename "$w")"
    done
    ejecutar sudo install -m 0644 "$AURORA_SRC"/colores/*.colors /usr/local/share/color-schemes/
    ejecutar sudo install -m 0644 "$AURORA_SRC"/aplicaciones/*.desktop /usr/local/share/applications/
    # Los Ajustes de Aurora sustituyen a los de KDE en el lanzador (siguen en «Más opciones del sistema»)
    if [[ -f /usr/share/applications/systemsettings.desktop ]]; then
        if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
            ejecutar "ocultar systemsettings.desktop del lanzador"
        else
            sed '/^\[Desktop Entry\]/a NoDisplay=true' /usr/share/applications/systemsettings.desktop \
                | sudo tee /usr/local/share/applications/systemsettings.desktop >/dev/null
        fi
    fi
    ejecutar sudo install -m 0755 "$AURORA_SRC"/bin/* /usr/local/bin/
    # Un solo servicio da los datos a todos los widgets (se abre solo cuando alguno le pregunta)
    ejecutar sudo install -d -m 0755 /usr/local/share/dbus-1/services
    ejecutar sudo install -m 0644 "$AURORA_SRC"/dbus/*.service /usr/local/share/dbus-1/services/
    # Modo examen: bloquear webs necesita tocar /etc/hosts. Solo esa orden (que solo acepta nombres
    # de web) puede usarse con sudo sin contraseña, y solo por los administradores del PC.
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "crear /etc/sudoers.d/aurora-modo"
    else
        printf '%%sudo ALL=(root) NOPASSWD: /usr/local/bin/aurora-modo-webs\n' | sudo tee /etc/sudoers.d/aurora-modo >/dev/null
        sudo chmod 440 /etc/sudoers.d/aurora-modo
        sudo visudo -cf /etc/sudoers.d/aurora-modo >/dev/null 2>&1 || { sudo rm -f /etc/sudoers.d/aurora-modo; aviso "Modo examen: no se pudo permitir el bloqueo de webs."; }
    fi
    # foto de perfil: si es la de serie (el logo de KDE), tus iniciales sobre el degradado de Auraxia
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "aurora-avatar"
    else
        /usr/local/bin/aurora-avatar || aviso "No se pudo poner la foto de perfil de Aurora."
    fi
    _aurora_iconos_barra
    _aurora_estilo_ventanas
    _aurora_grabar_pantalla
    ejecutar sudo gtk-update-icon-cache -f -q /usr/local/share/icons/Aurora || true
    ejecutar sudo gtk-update-icon-cache -f -q /usr/local/share/icons/AuroraOscuro || true
    # Plasma guarda los iconos ya dibujados: se borra esa copia para que salgan los nuevos (vectoriales)
    ejecutar rm -rf "$HOME/.cache/icon-cache.kcache" "$HOME/.cache/plasmashell/qmlcache" 2>/dev/null || true

    # 3) Librería de Claude para el modo «Nube» de Auraxia (entorno aparte, no toca el Python del sistema)
    if [[ -x "$AURORA_DST/venv/bin/python3" ]] && "$AURORA_DST/venv/bin/python3" -c "import anthropic" 2>/dev/null; then
        ok "Auraxia: modo nube listo"
    else
        info "Preparando el modo nube de Auraxia (librería oficial de Claude)..."
        ejecutar sudo python3 -m venv --system-site-packages "$AURORA_DST/venv" \
            && ejecutar sudo "$AURORA_DST/venv/bin/pip" install --quiet --upgrade anthropic \
            || aviso "No se pudo instalar la librería de Claude. Auraxia funcionará en modo local."
    fi

    # 3b) Dictado por voz (Whisper en la gráfica) y teclado virtual (dictado y control del PC)
    _aurora_voz_y_teclado

    # 3c) Traductor sin internet (Super+T), subtítulos en directo y Auraxia tutora
    _aurora_traductor_y_tutora

    # 4) Copia de seguridad de tu escritorio actual
    _aurora_copia_seguridad

    # 5) Fuentes, iconos, animaciones
    info "Fuentes (Inter y JetBrains Mono), iconos y animaciones..."
    _kw --file kdeglobals --group General --key font "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    _kw --file kdeglobals --group General --key menuFont "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    _kw --file kdeglobals --group General --key toolBarFont "Inter,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    _kw --file kdeglobals --group General --key smallestReadableFont "Inter,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    _kw --file kdeglobals --group General --key fixed "JetBrains Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    _kw --file kdeglobals --group WM --key activeFont "Inter,10,-1,5,600,0,0,0,0,0,0,0,0,0,0,1"
    _kw --file kdeglobals --group Icons --key Theme "Aurora"
    # Letras nítidas (pensado para monitores 2K/4K): suavizado, «hinting» ligero y subpíxel
    _kw --file kdeglobals --group General --key XftAntialias true
    _kw --file kdeglobals --group General --key XftHintStyle hintslight
    _kw --file kdeglobals --group General --key XftSubPixel rgb
    if [[ "${MODO_SIMULAR:-0}" == "0" ]]; then
        mkdir -p "$HOME/.config/fontconfig/conf.d"
        cat >"$HOME/.config/fontconfig/conf.d/90-aurora-nitido.conf" <<'FIN'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<!-- Aurora: letras nítidas en cualquier monitor (también 2K y 4K) -->
<fontconfig>
  <match target="font">
    <edit name="antialias" mode="assign"><bool>true</bool></edit>
    <edit name="hinting" mode="assign"><bool>true</bool></edit>
    <edit name="hintstyle" mode="assign"><const>hintslight</const></edit>
    <edit name="rgba" mode="assign"><const>rgb</const></edit>
    <edit name="lcdfilter" mode="assign"><const>lcddefault</const></edit>
  </match>
</fontconfig>
FIN
    fi
    local cambiar_iconos
    # (solo si hace falta: esta herramienta de Plasma a veces se cierra con un aviso de fallo, sin
    # consecuencias, y aurora-tema ya pone los iconos que tocan al final)
    if [[ "$(kreadconfig6 --file kdeglobals --group Icons --key Theme 2>/dev/null)" != Aurora* ]]; then
        for cambiar_iconos in /usr/lib/*/libexec/plasma-changeicons /usr/libexec/plasma-changeicons; do
            [[ -x "$cambiar_iconos" ]] && { ejecutar "$cambiar_iconos" Aurora >/dev/null 2>&1 || true; break; }
        done
    fi
    _kw --file kdeglobals --group KDE --key AnimationDurationFactor 0.7
    _kw --file kdeglobals --group KDE --key SingleClick false

    # 6) Ventanas: botones de colores a la izquierda, desenfoque, animación de minimizar tipo Mac
    info "Ventanas estilo Mac..."
    # «aurorae.v2» es la versión nueva y más rápida del motor de bordes (Plasma 6.4+)
    local motor_bordes="org.kde.kwin.aurorae"
    compgen -G "/usr/lib/*/qt6/plugins/org.kde.kdecoration3/org.kde.kwin.aurorae.v2.so" >/dev/null && motor_bordes="org.kde.kwin.aurorae.v2"
    _kw --file kwinrc --group org.kde.kdecoration2 --key library "$motor_bordes"
    _kw --file kwinrc --group org.kde.kdecoration2 --key theme "__aurorae__svg__AuroraClaro"
    _kw --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft "XIA"
    _kw --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ""
    _kw --file kwinrc --group org.kde.kdecoration2 --key BorderSize "Normal"
    if systemd-detect-virt --vm --quiet 2>/dev/null; then
        _kw --file kwinrc --group Plugins --key aurora_vidrioEnabled false      # ver 6a
    else
        _aurora_vidrio
    fi
    _kw --file kwinrc --group Plugins --key magiclampEnabled true
    _kw --file kwinrc --group Plugins --key squashEnabled false
    # Alt+Tab: tira de cristal con las ventanas (tabbox/aurora)
    _kw --file kwinrc --group TabBox --key LayoutName "aurora"
    _kw --file kwinrc --group TabBox --key HighlightWindows false
    # Animaciones de ventanas, todas con el mismo movimiento: abrir (desde su icono del dock), cerrar,
    # maximizar y colocar las hace el efecto de Aurora; minimizar, la «lámpara mágica»; y se oscurece
    # el fondo cuando una ventana pide la contraseña
    _kw --file kwinrc --group Plugins --key aurora_ventanasEnabled true
    _kw --file kwinrc --group Plugins --key scaleEnabled false
    _kw --file kwinrc --group Plugins --key maximizeEnabled false
    _kw --file kwinrc --group Plugins --key fullscreenEnabled false
    # Llevar una ventana a la isla para colocarla, «¿Qué pones al lado?» y el hueco de cristal
    _kw --file kwinrc --group Plugins --key aurora_colocarEnabled true
    _kw --file kwinrc --group Outline --key QmlPath "kwin/outline/aurora/outline.qml"
    # Todas las ventanas a la vez (Super+Mayús+W o la esquina de arriba a la derecha) y esquinas
    # (Ajustes › Ventanas); la esquina que Plasma trae para su vista general se deja libre
    _kw --file kwinrc --group Plugins --key aurora_todasEnabled true
    _kw --file kwinrc --group Effect-overview --key BorderActivate 9
    _kw --file kwinrc --group Plugins --key glideEnabled false
    _kw --file kwinrc --group Plugins --key fadeEnabled false
    _kw --file kwinrc --group Plugins --key dimscreenEnabled true
    _kw --file kwinrc --group Effect-magiclamp --key AnimationDuration 300
    # ventanitas de la barra (Centro de control, calendario...): entran y salen rápido, como los
    # paneles del vídeo de referencia (0,15 s al abrir, 0,13 s al cerrar)
    _kw --file kwinrc --group Effect-slidingpopups --key SlideInTime 150
    _kw --file kwinrc --group Effect-slidingpopups --key SlideOutTime 130
    # Arrastrar una ventana al borde la coloca en media pantalla / maximiza (como Windows)
    _kw --file kwinrc --group Windows --key ElectricBorderMaximize true
    _kw --file kwinrc --group Windows --key ElectricBorderTiling true

    # 6a) Máquina virtual (o PC sin aceleración gráfica): efectos más ligeros para que vaya fluido.
    #     El desenfoque detrás de menús y paneles es lo que más cuesta sin gráfica de verdad.
    if systemd-detect-virt --vm --quiet 2>/dev/null; then
        info "Máquina virtual detectada: efectos ligeros (sin desenfoque y animaciones más cortas)."
        _kw --file kwinrc --group Plugins --key blurEnabled false
        _kw --file kwinrc --group Plugins --key magiclampEnabled false
        _kw --file kdeglobals --group KDE --key AnimationDurationFactor 0.5
        _kw --file breezerc --group Style --key MenuOpacity 100
    fi

    # 6b) Esquinas redondeadas en TODAS las ventanas (también Chrome, VS Code, Claude...)
    #     Efecto «Rounded Corners» de KWin, del repositorio de su autor (se actualiza con Kubuntu)
    _aurora_esquinas_redondas

    # 6c) Dock estilo Mac: sin recuadros, con un puntito bajo las apps abiertas
    if existe_comando plasma-apply-desktoptheme && qdbus6 org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; then
        ejecutar plasma-apply-desktoptheme Aurora >/dev/null 2>&1 || _kw --file plasmarc --group Theme --key name "Aurora"
    else
        _kw --file plasmarc --group Theme --key name "Aurora"
    fi

    # 6d) Temas globales «Aurora claro» y «Aurora oscuro»: son los que salen en
    #     Preferencias del sistema > Ajustes rápidos (claro / oscuro / automático)
    local tg
    ejecutar sudo install -d -m 0755 /usr/local/share/plasma/look-and-feel
    for tg in claro oscuro; do
        _aurora_copiar_dir "$AURORA_SRC/temas-globales/org.aurora.$tg" "/usr/local/share/plasma/look-and-feel/org.aurora.$tg"
        # pantalla de apagar / reiniciar / cerrar sesión de Aurora (la misma en claro y oscuro)
        ejecutar sudo cp -r "$AURORA_SRC/temas-globales/comun/logout" "/usr/local/share/plasma/look-and-feel/org.aurora.$tg/contents/logout"
        ejecutar sudo sed -i "s/^library=.*/library=$motor_bordes/" "/usr/local/share/plasma/look-and-feel/org.aurora.$tg/contents/defaults"
        # sin el estilo «aurora» compilado, los temas globales usan Kvantum directamente
        _aurora_hay_estilo || ejecutar sudo sed -i "s/^widgetStyle=aurora/widgetStyle=kvantum/" "/usr/local/share/plasma/look-and-feel/org.aurora.$tg/contents/defaults"
    done
    _kw --file kcminputrc --group Mouse --key cursorTheme "AuroraCursor"
    _kw --file kcminputrc --group Mouse --key cursorSize 24
    _kw --file kdeglobals --group KDE --key LookAndFeelPackage "org.aurora.claro"
    _kw --file kdeglobals --group KDE --key DefaultLightLookAndFeel "org.aurora.claro"
    _kw --file kdeglobals --group KDE --key DefaultDarkLookAndFeel "org.aurora.oscuro"
    _kw --file kdeglobals --group KDE --key AutomaticLookAndFeel true

    # 6e) Estilo de las ventanas: Kvantum con el tema Aurora (menús de cristal, esquinas
    #     redondeadas, filas compactas). «kvantum» usa Aurora y «kvantum-dark» usa AuroraDark, así
    #     el cambio claro/oscuro se aplica al momento en las ventanas abiertas (lo hacen los temas
    #     globales y aurora-tema). Sin Kvantum instalado se queda el estilo de KDE.
    if [[ -d /usr/share/Kvantum/Aurora ]] || [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        _kw --file "$HOME/.config/Kvantum/kvantum.kvconfig" --group General --key theme "Aurora"
        # el menú del clic derecho del escritorio (plasmashell) no puede ser transparente: su propio
        # tema, sin sombra (si no, sale un recuadro oscuro alrededor)
        if [[ -d /usr/share/Kvantum/AuroraEscritorio ]] || [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
            _kw --file "$HOME/.config/Kvantum/kvantum.kvconfig" --group Applications --key AuroraEscritorio "plasmashell"
        fi
        # Archivos con su propio tono: barra lateral más clara que los archivos y selección suave
        if [[ -d /usr/share/Kvantum/AuroraArchivos ]] || [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
            _kw --file "$HOME/.config/Kvantum/kvantum.kvconfig" --group Applications --key AuroraArchivos "dolphin"
        fi
        local estilo=kvantum
        _aurora_hay_estilo && estilo=aurora
        if /usr/local/bin/aurora-tema estado 2>/dev/null | grep -q "^Ahora: oscuro"; then
            _kw --file kdeglobals --group KDE --key widgetStyle "$estilo-dark"
        else
            _kw --file kdeglobals --group KDE --key widgetStyle "$estilo"
        fi
    fi
    # el cristal elegido en Aspecto se rehace a partir de los temas recién instalados
    ejecutar /usr/local/bin/aurora-cristal repetir || true
    systemd-detect-virt --vm --quiet 2>/dev/null || _kw --file breezerc --group Style --key MenuOpacity 82
    # Menú del clic derecho en el escritorio más simple (como en Mac): se quitan las opciones técnicas.
    # Se deja «Editar widgets» (antes «Entrar en el modo de edición»): desde ahí se mueven, añaden
    # y quitan los widgets. «Ajustes de pantalla» también se queda.
    # OJO: si existe el grupo [ActionPlugins][0], Plasma ya no pone sus valores de fábrica, así que
    # hay que decirle qué hace cada botón (sin esto el clic derecho del escritorio no hace nada).
    local opcion
    _kw --file plasma-org.kde.plasma.desktop-appletsrc --group ActionPlugins --group 0 \
        --key "RightButton;NoModifier" "org.kde.contextmenu"
    _kw --file plasma-org.kde.plasma.desktop-appletsrc --group ActionPlugins --group 0 \
        --key "MiddleButton;NoModifier" "org.kde.paste"
    _kw --file plasma-org.kde.plasma.desktop-appletsrc --group ActionPlugins --group 0 \
        --group "RightButton;NoModifier" --key "edit mode" true
    _kw --file plasma-org.kde.plasma.desktop-appletsrc --group ActionPlugins --group 0 \
        --group "RightButton;NoModifier" --key "_display_settings" true
    for opcion in "_open_terminal" "_run_command" "_lock_screen" \
                  "_logout" "_add panel" "manage activities" "remove"; do
        _kw --file plasma-org.kde.plasma.desktop-appletsrc --group ActionPlugins --group 0 \
            --group "RightButton;NoModifier" --key "$opcion" false
    done

    # 6f) Explorador de archivos: sin barra de menús (todo queda en el botón ☰ de la barra),
    #     botones solo con icono, iconos de línea en la barra lateral y carpetas grandes.
    _kw --file dolphinrc --group MainWindow --key MenuBar "Disabled"
    _kw --file dolphinrc --group MainWindow --group "Toolbar mainToolBar" --key ToolButtonStyle "IconOnly"
    _kw --file dolphinrc --group MainWindow --group "Toolbar mainToolBar" --key IconSize 16
    _kw --file dolphinrc --group PlacesPanel --key IconSize 16
    _kw --file dolphinrc --group IconsMode --key IconSize 64
    _kw --file dolphinrc --group General --key ShowZoomSlider false
    # sin el circulito de «seleccionar» encima de cada icono (la selección es la pastilla violeta)
    _kw --file dolphinrc --group General --key ShowSelectionToggle false
    _kw --file dolphinrc --group General --key ShowSpaceInfo false
    # Barra de arriba como la maqueta: ‹ › ruta · cuadrícula/lista/detalles · buscar · ⋯
    # (si ya la habías cambiado tú a mano, se guarda una copia)
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "poner la barra de herramientas de Archivos como la maqueta"
    else
        local rc="$HOME/.local/share/kxmlgui5/dolphin/dolphinui.rc"
        mkdir -p "$(dirname "$rc")"
        if [[ -f "$rc" ]] && ! grep -q "maqueta de Aurora" "$rc"; then
            cp "$rc" "$rc.antes-de-aurora"
        fi
        cp "$AURORA_SRC/plasma/archivos/dolphinui.rc" "$rc"
    fi
    # Barra lateral: Favoritos, Ubicaciones y Etiquetas (sin «Remoto», «Recientes» ni «Buscar»)
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "ordenar la barra lateral del explorador (aurora-lugares) y repetirlo al entrar"
    else
        mkdir -p "$HOME/.config/autostart"
        cp "$AURORA_SRC/aplicaciones/aurora-lugares.desktop" "$HOME/.config/autostart/aurora-lugares.desktop"
        /usr/local/bin/aurora-lugares 2>/dev/null || true
    fi

    # 7) Atajos de teclado (lo mejor de Windows y de Mac)
    info "Atajos de teclado..."
    # Super+Espacio: Buscador (apps, archivos, acciones, portapapeles y preguntar a Auraxia), como el Spotlight
    # Super+A: Auraxia directamente
    _kw --file kglobalshortcutsrc --group services --group aurora-buscar.desktop --key _launch "Meta+Space"
    _kw --file kglobalshortcutsrc --group services --group auraxia.desktop --key _launch "Meta+A"
    _kw --file kglobalshortcutsrc --group services --group org.kde.dolphin.desktop --key _launch "Meta+E"
    # Pulsar solo la tecla Super (Windows) abre el lanzador de aplicaciones de Aurora
    _kw --file kwinrc --group ModifierOnlyShortcuts --key Meta "org.aurora.Apps,/Apps,org.aurora.Apps,alternar"
    # (Aplicaciones ya se abre con la tecla Super sola; se quita su antiguo Super+A)
    _kw --file kglobalshortcutsrc --group services --group aurora-apps.desktop --key _launch "none"
    _kw --file kglobalshortcutsrc --group services --group org.kde.plasma-systemmonitor.desktop --key _launch "Ctrl+Shift+Esc"
    # Super+Shift+S: captura inteligente de Aurora (la de Spectacle sigue en Super+Mayús+Impr)
    _kw --file kglobalshortcutsrc --group services --group org.kde.spectacle.desktop --key RectangularRegionScreenShot "Meta+Shift+Print"
    _kw --file kglobalshortcutsrc --group services --group aurora-captura.desktop --key _launch "Meta+Shift+S"
    # Super+D: dictado por voz (Plasma lo usaba para «Mostrar el escritorio»: pasa a Super+Ctrl+D)
    _kw --file kglobalshortcutsrc --group kwin --key "Show Desktop" "Meta+Ctrl+D,Meta+D,Mostrar el escritorio"
    _kw --file kglobalshortcutsrc --group services --group aurora-dictado.desktop --key _launch "Meta+D"
    _kw --file kglobalshortcutsrc --group services --group aurora-ordenes.desktop --key _launch "Meta+Shift+D"
    _kw --file kglobalshortcutsrc --group services --group aurora-pegar-movil.desktop --key _launch "Meta+Shift+V"
    _kw --file kglobalshortcutsrc --group services --group aurora-oyente-alternar.desktop --key _launch "Meta+Shift+A"
    _kw --file kglobalshortcutsrc --group services --group aurora-traducir.desktop --key _launch "Meta+T"
    _kw --file kglobalshortcutsrc --group services --group aurora-redactar.desktop --key _launch "Meta+Shift+E"
    _kw --file kglobalshortcutsrc --group services --group aurora-subtitulos.desktop --key _launch "Meta+Shift+T"
    _kw --file kglobalshortcutsrc --group services --group org.kde.krunner.desktop --key _launch $'Alt+Space\tAlt+F2\tSearch'
    # Plasma tiene los atajos en memoria y reescribe kglobalshortcutsrc con lo suyo, así que lo de arriba
    # solo vale para una sesión nueva. Super+D y Super+Mayús+S se aplican también por D-Bus (ahora y
    # cada vez que se entra en la sesión), que es lo que Plasma respeta.
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "crear ~/.config/autostart/aurora-atajos.desktop"
    else
        mkdir -p "$HOME/.config/autostart"
        cp "$AURORA_SRC/aplicaciones/aurora-atajos.desktop" "$HOME/.config/autostart/aurora-atajos.desktop"
        # modos: si el PC se apagó en medio de un examen o del cine, al entrar se deja todo como estaba
        cp "$AURORA_SRC/aplicaciones/aurora-modo-restaurar.desktop" "$HOME/.config/autostart/aurora-modo-restaurar.desktop"
        if busctl --user status org.kde.kglobalaccel >/dev/null 2>&1; then
            /usr/local/bin/aurora-atajos >/dev/null 2>&1 && ok "Atajos: Super+D dictado, Super+Mayús+D órdenes por voz, Super+Mayús+A «Oye Auraxia», Super+Mayús+S captura, Super+Mayús+E escribir con Auraxia, Super+Ctrl+D mostrar escritorio, Super+W widgets del dock, Super+M modos, Super+T traducir, Super+Mayús+T subtítulos" \
                || aviso "No se pudieron cambiar los atajos ahora; se aplicarán al volver a entrar en la sesión."
        fi
    fi
    # Contraseñas: KeePassXC queda como motor escondido (bandeja, sin preguntas) y Chrome lo encuentra
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "aurora-contrasenas preparar"
    else
        python3 "$AURORA_SRC/contrasenas/contrasenas.py" preparar >/dev/null 2>&1 \
            && ok "Contraseñas: lista (ábrela desde el dock y crea tu contraseña maestra)" \
            || aviso "No se pudo preparar Contraseñas para Chrome"
    fi
    # Portapapeles con historial (Super+V, como en Windows)
    _kw --file kglobalshortcutsrc --group plasmashell --key "show-on-mouse-pos" "Meta+V,Meta+V,Mostrar elementos del portapapeles en la posición del ratón"
    _kw --file klipperrc --group General --key MaxClipItems 50

    # 8) Programas de Windows (.exe / .msi) con doble clic
    info "Programas de Windows con doble clic..."
    ejecutar xdg-mime default aurora-exe.desktop application/x-ms-dos-executable application/x-msdownload \
        application/x-msi application/vnd.microsoft.portable-executable application/x-msdos-program \
        application/x-ms-shortcut application/x-ms-installer || true
    existe_comando wine || aviso "Wine aún no está instalado: los .exe pedirán instalarlo (módulo «windows»)."

    # 9) Modo claro / oscuro automático (claro de 8:00 a 20:00)
    info "Modo claro/oscuro automático..."
    ejecutar install -d "$HOME/.config/systemd/user"
    ejecutar install -m 0644 "$AURORA_SRC"/systemd/aurora-tema.{service,timer} "$HOME/.config/systemd/user/"
    if systemctl --user show-environment >/dev/null 2>&1; then
        ejecutar systemctl --user daemon-reload
        ejecutar systemctl --user enable --now aurora-tema.timer || aviso "No se pudo activar el cambio automático (se puede hacer a mano con: aurora-tema auto)."
    else
        aviso "No se pudo activar el temporizador ahora; se activará al reiniciar la sesión."
        ejecutar install -d "$HOME/.config/systemd/user/timers.target.wants"
        ejecutar ln -sf "$HOME/.config/systemd/user/aurora-tema.timer" "$HOME/.config/systemd/user/timers.target.wants/aurora-tema.timer"
    fi

    # 10) Iconos de Aurora en las apps del dock y lista del dock
    info "Dock con tus apps..."
    local lanzadores=() finales=() par clave candidatos app
    local -a dock=(
        "files|org.kde.dolphin.desktop"
        "apps|aurora-apps.desktop"
        "auraxia|auraxia.desktop"
        "imagenes|aurora-imagenes.desktop"
        "claude|claude-desktop.desktop claude.desktop *claude*.desktop *Claude*.desktop"
        "web|google-chrome.desktop firefox_firefox.desktop firefox.desktop org.mozilla.firefox.desktop"
        "whatsapp|aurora-whatsapp.desktop"
        "movil|aurora-movil.desktop"
        "term|org.kde.konsole.desktop"
        "code|com.microsoft.VSCode.desktop code.desktop code_code.desktop com.visualstudio.code.desktop code-oss.desktop *vscode*.desktop *visual-studio-code*.desktop code*.desktop"
        "office|libreoffice-startcenter.desktop"
        "music|com.spotify.Client.desktop spotify.desktop vlc.desktop org.kde.elisa.desktop"
        "game|steam.desktop"
        "settings|aurora-ajustes.desktop systemsettings.desktop"
        "contrasenas|aurora-contrasenas.desktop"
        "down|aurora-descargas.desktop"
        "trash|aurora-papelera.desktop"
    )
    for par in "${dock[@]}"; do
        clave="${par%%|*}"; candidatos="${par#*|}"
        # ISO: Spotify puede quedar pendiente para el primer arranque; su sitio en el dock se guarda igual
        if [[ "$clave" == music ]] && grep -qsx com.spotify.Client /var/lib/aurora-flatpak-pendientes; then
            lanzadores+=("applications:com.spotify.Client.desktop")
            continue
        fi
        # shellcheck disable=SC2086
        if app="$(_aurora_buscar_app $candidatos)"; then
            [[ "$app" == aurora-* || "$app" == auraxia.desktop || "$app" == *[Ss]potify* ]] || _aurora_icono_app "$app" "aurora-$clave"
            if [[ "$clave" == down || "$clave" == trash ]]; then
                # tras la rayita del dock, como Descargas y Papelera en el Mac
                finales+=("\"file:///usr/local/share/applications/$app\"")
            else
                lanzadores+=("applications:$app")
            fi
        elif [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
            lanzadores+=("applications:${candidatos%% *}")
        else
            saltado "Dock: no está instalada la app de «$clave»"
        fi
    done
    local lista_js
    lista_js="$(IFS=,; echo "${lanzadores[*]}")"; lista_js="\"$lista_js\""
    local finales_js
    finales_js="$(IFS=,; echo "${finales[*]}")"

    # 11) Barra superior, dock, fondo y widgets (se aplica dentro de Plasma)
    local js="$HOME/.local/share/aurora/disposicion.js"
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "crear $js con el dock: ${lanzadores[*]}"
    else
        mkdir -p "$(dirname "$js")"
        # Los widgets se colocan solo la primera vez: si luego quitas o mueves alguno,
        # reinstalar o reiniciar no los vuelve a poner. (Para volver a colocarlos todos:
        # AURORA_WIDGETS=1 ./instalar.sh --solo interfaz)
        local marca_widgets="$(dirname "$js")/widgets-colocados" poner_widgets=true
        if [[ ( -f "$marca_widgets" || -f "$js" ) && "${AURORA_WIDGETS:-0}" != "1" ]]; then
            poner_widgets=false
            info "Widgets: se respetan los que tienes ahora (no se vuelven a colocar)."
        fi
        # Dock dinámico (se esconde si una ventana lo tapa); se respeta lo que elegiste con aurora-dock
        local modo_dock=inteligente hiding_dock=dodgewindows
        [[ -f "$HOME/.config/aurora/dock.conf" ]] && modo_dock="$(sed -n 's/^MODO=//p' "$HOME/.config/aurora/dock.conf")"
        # Estilo: «aurora» = dock propio con lupa (lo normal); «clasico» = el de Plasma (aurora-dock clasico)
        local estilo_dock=aurora
        [[ -f "$HOME/.config/aurora/dock.conf" ]] && estilo_dock="$(sed -n 's/^ESTILO=//p' "$HOME/.config/aurora/dock.conf")"
        [[ "$estilo_dock" == clasico ]] || estilo_dock=aurora
        case "$modo_dock" in
            ocultar) hiding_dock=autohide ;;
            fijo) if [[ "$estilo_dock" == clasico ]]; then hiding_dock=none; else hiding_dock=windowscover; fi ;;
        esac
        sed -e "s|__LANZADORES__|$lista_js|" \
            -e "s|__DOCK__|$hiding_dock|" \
            -e "s|__ESTILODOCK__|$estilo_dock|" \
            -e "s|__FINALES__|$finales_js|" \
            -e "s|__FONDO__|file:///usr/local/share/wallpapers/Aurora|" \
            -e "s|__WIDGETS__|$poner_widgets|" \
            "$AURORA_SRC/plasma/disposicion.js" >"$js"
        if [[ "$poner_widgets" == "true" ]]; then
            { cat "$AURORA_SRC/plasma/widgets.js"; } >"$(dirname "$js")/widgets.js"
        else
            echo "// Widgets ya colocados: no se tocan" >"$(dirname "$js")/widgets.js"
        fi
        # Un arranque pendiente de una instalación anterior podría volver a poner los widgets
        rm -f "$HOME/.config/autostart/aurora-disposicion.desktop"
    fi
    # Fondo también en la pantalla de bloqueo
    _kw --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file:///usr/local/share/wallpapers/Aurora"

    ejecutar kbuildsycoca6 --noincremental >/dev/null 2>&1 || true

    if [[ "${MODO_SIMULAR:-0}" == "0" ]] && qdbus6 org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; then
        info "Colocando la barra superior, el dock y los widgets..."
        if qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$(cat "$js")" >/dev/null; then
            # Se reinicia el escritorio para que cargue los widgets nuevos (tarda unos segundos)
            # y después se colocan los widgets, ya con el escritorio limpio.
            _aurora_reiniciar_escritorio
            qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
                "$(cat "$(dirname "$js")/widgets.js")" >/dev/null || aviso "No se pudieron colocar todos los widgets."
            touch "$(dirname "$js")/widgets-colocados"
            ok "Escritorio Aurora colocado"
        else
            aviso "Plasma no aceptó la disposición. Se intentará al volver a entrar en la sesión."
            _aurora_disposicion_al_entrar "$js"
        fi
    else
        info "No estás dentro de Plasma ahora mismo: el escritorio se colocará al entrar en la sesión."
        _aurora_disposicion_al_entrar "$js"
    fi

    # 12) Isla dinámica (música, volumen, descargas, Auraxia, servidores)
    info "Isla dinámica en la barra de arriba..."
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "crear ~/.config/autostart/aurora-isla.desktop"
    else
        mkdir -p "$HOME/.config/autostart"
        cp "$AURORA_SRC/aplicaciones/aurora-isla.desktop" "$HOME/.config/autostart/aurora-isla.desktop"
        # «Oye Auraxia»: escucha su nombre desde que entras (se apaga en Ajustes, Centro de control o Super+Mayús+A)
        cp "$AURORA_SRC/aplicaciones/aurora-oyente.desktop" "$HOME/.config/autostart/aurora-oyente.desktop"
        cp "$AURORA_SRC/aplicaciones/aurora-apps-inicio.desktop" "$HOME/.config/autostart/aurora-apps-inicio.desktop"
    fi
    # WhatsApp al encender el PC: opcional (así llegan sus avisos sin abrirlo a mano). Apagado de serie.
    if [[ "${AURORA_WHATSAPP_INICIO:-0}" == "1" ]]; then
        ejecutar cp "$AURORA_SRC/aplicaciones/aurora-whatsapp.desktop" "$HOME/.config/autostart/aurora-whatsapp.desktop"
    fi
    # Volumen y brillo: los enseña el indicador de Aurora (arriba a la derecha, lo lleva la isla).
    # Se apaga el indicador de Plasma (el del centro de abajo) para que no salgan dos.
    _kw --file plasmaparc --group General --key VolumeOsd false
    _kw --file plasmaparc --group General --key MuteOsd false
    _kw --file plasmarc --group OSD --key Enabled false

    # 12b) Fondo dinámico (la luz del paisaje cambia poco a poco con la hora del día)
    info "Fondo dinámico..."
    ejecutar install -m 0644 "$AURORA_SRC"/systemd/aurora-fondo.{service,timer} "$HOME/.config/systemd/user/"
    if [[ "${MODO_SIMULAR:-0}" == "0" && ! -f "$HOME/.config/aurora/fondo.conf" ]]; then
        mkdir -p "$HOME/.config/aurora"
        printf '# Fondo de pantalla: dinamico (cambia con la hora) o clasico (aurora día/noche)\nFONDO=dinamico\n' \
            >"$HOME/.config/aurora/fondo.conf"
    fi
    if systemctl --user show-environment >/dev/null 2>&1; then
        ejecutar systemctl --user daemon-reload
        ejecutar systemctl --user enable --now aurora-fondo.timer || true
    else
        ejecutar install -d "$HOME/.config/systemd/user/timers.target.wants"
        ejecutar ln -sf "$HOME/.config/systemd/user/aurora-fondo.timer" "$HOME/.config/systemd/user/timers.target.wants/aurora-fondo.timer"
    fi

    # 12c) Pantalla de bloqueo: reloj de Aurora (y el mismo fondo que el escritorio)
    info "Pantalla de bloqueo de Aurora..."
    ejecutar sudo /usr/local/bin/aurora-bloqueo sincronizar || aviso "No se pudo poner el reloj de Aurora en la pantalla de bloqueo."
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "crear /etc/apt/apt.conf.d/99-aurora-bloqueo (rehace la pantalla de bloqueo tras cada actualización)"
    else
        printf '%s\n' '// Aurora: tras actualizar Kubuntu, rehace la pantalla de bloqueo con el reloj de Aurora' \
            'DPkg::Post-Invoke { "if [ -x /usr/local/bin/aurora-bloqueo ]; then /usr/local/bin/aurora-bloqueo sincronizar >/dev/null 2>&1 || true; fi"; };' \
            | sudo tee /etc/apt/apt.conf.d/99-aurora-bloqueo >/dev/null
    fi

    # 13) Encendido, inicio de sesión y pantalla de carga
    _aurora_arranque

    # 14) Colores según la hora + recargar ventanas
    # (si el usuario eligió iconos tintados o de cristal, se rehacen con los iconos nuevos)
    ejecutar /usr/local/bin/aurora-iconos generar || true
    ejecutar /usr/local/bin/aurora-tema forzar || true
    if [[ "${MODO_SIMULAR:-0}" == "0" ]] && qdbus6 org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; then
        /usr/local/bin/aurora-fondo forzar >/dev/null 2>&1 || true
    fi
    ejecutar qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true

    # La isla se arranca al final, cuando la barra y las ventanas ya se han recolocado
    if [[ "${MODO_SIMULAR:-0}" == "0" ]] && qdbus6 org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; then
        /usr/local/bin/aurora-isla salir >/dev/null 2>&1 || true
        setsid sh -c 'sleep 3; exec /usr/local/bin/aurora-isla' >/dev/null 2>&1 < /dev/null &
        ok "Isla dinámica en marcha"
        /usr/local/bin/aurora-apps salir >/dev/null 2>&1 || true
        setsid sh -c 'sleep 2; exec /usr/local/bin/aurora-apps --fondo' >/dev/null 2>&1 < /dev/null &
        ok "Lanzador de aplicaciones listo (tecla Super)"
    fi

    ok "Interfaz Aurora instalada"
    aviso "Cierra sesión y vuelve a entrar para que los atajos y las fuentes queden perfectos."
    info "Isla dinámica: música, volumen, descargas y Auraxia. Prueba: aurora-isla aviso \"Hola\" \"Soy la isla\""
    info "Atajos: Super aplicaciones · Super+Espacio buscador · Super+A Auraxia · Super+E archivos · Super+V portapapeles"
    info "        Super+flechas colocar ventanas · Ctrl+Shift+Esc tareas · Super+Shift+S captura o vídeo · Super+Shift+W todas las ventanas"
    info "        Espacio vista rápida del archivo elegido · Super+Shift+E escribir con Auraxia"
    info "        Super+D dictado por voz (hablas y se escribe donde esté el cursor)"
    info "        Super+Mayús+D órdenes por voz para Auraxia («abre Spotify», «siguiente canción»)"
    info "        «Auraxia, …» en voz alta: responde sin pulsar nada (Super+Mayús+A lo enciende o apaga)"
    info "        Super+T traduce lo seleccionado · Super+Mayús+T subtítulos en directo de lo que suena"
    info "        Auraxia › Tutora: contesta con tus apuntes · la isla te enseña el resumen del día"
    info "Modo claro/oscuro: automático (8:00-20:00). Para cambiarlo: aurora-tema claro | oscuro | auto"
}

# Dictado por voz: Whisper (faster-whisper) en el entorno de Aurora, con las librerías de CUDA si
# hay gráfica NVIDIA, y el modelo ya descargado. Teclado virtual: ydotoold como servicio del sistema
# (solo tu usuario puede usarlo), para que el dictado y Auraxia escriban en cualquier ventana.
_aurora_voz_y_teclado() {
    local py="$AURORA_DST/venv/bin/python3"
    if [[ ! -x "$py" && "${MODO_SIMULAR:-0}" == "0" ]]; then
        ejecutar sudo python3 -m venv --system-site-packages "$AURORA_DST/venv" || true
    fi
    if [[ "${MODO_SIMULAR:-0}" == "0" ]] && "$py" -c "import faster_whisper" 2>/dev/null; then
        ok "Dictado: reconocimiento de voz ya instalado"
    else
        info "Dictado: instalando el reconocimiento de voz (Whisper, sin internet una vez instalado)..."
        ejecutar sudo "$AURORA_DST/venv/bin/pip" install --quiet --upgrade faster-whisper \
            || aviso "No se pudo instalar el reconocimiento de voz (el dictado avisará)."
    fi
    local modelo="small"
    if hay_gpu_nvidia; then
        modelo="large-v3-turbo"
        if [[ "${MODO_SIMULAR:-0}" == "1" ]] || ! "$py" -c "import nvidia.cudnn.lib, nvidia.cublas.lib" 2>/dev/null; then
            info "Dictado: librerías para usar la RTX (cuBLAS y cuDNN, ~1 GB)..."
            ejecutar sudo "$AURORA_DST/venv/bin/pip" install --quiet nvidia-cublas-cu12 "nvidia-cudnn-cu12==9.*" \
                || aviso "Sin librerías de CUDA: el dictado irá con el procesador."
        fi
    fi
    # el modelo se descarga ahora (unos 1,6 GB con gráfica; 0,5 GB sin ella) para que el primer dictado sea al momento
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "descargar el modelo de voz $modelo"
    elif "$py" -c "import faster_whisper" 2>/dev/null; then
        info "Dictado: descargando el modelo de voz ($modelo)..."
        "$py" -c "from faster_whisper.utils import download_model; download_model('$modelo')" >/dev/null 2>&1 \
            && ok "Dictado listo: Super+D" || aviso "El modelo de voz se descargará la primera vez que dictes."
    fi

    # «Oye Auraxia»: Whisper pequeño (en el procesador) que confirma que dijiste «Auraxia», y una voz
    # española (Piper) por si activas «Contestar también en voz alta». Todo se queda en el PC.
    local confirmar
    confirmar="$(python3 -c 'import json;print(json.load(open("'"$AURORA_SRC"'/oyente/modelos/auraxia.json")).get("confirmar","base"))' 2>/dev/null || echo base)"
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "descargar el modelo de voz $confirmar y la voz española de Piper"
    elif "$py" -c "import faster_whisper" 2>/dev/null; then
        "$py" -c "from faster_whisper.utils import download_model; download_model('$confirmar')" >/dev/null 2>&1 \
            && ok "Oye Auraxia: confirmación de su nombre lista" || aviso "Oye Auraxia descargará su modelo la primera vez."
        if ! "$py" -c "import piper" 2>/dev/null; then
            ejecutar sudo "$AURORA_DST/venv/bin/pip" install --quiet "piper-tts>=1.3" \
                || aviso "Sin voz para contestar en voz alta (lo demás funciona igual)."
        fi
        local voz=/usr/local/share/aurora/voz base=https://huggingface.co/rhasspy/piper-voices/resolve/v1.0.0/es/es_ES/sharvard/medium
        if [[ ! -f "$voz/es_ES-sharvard-medium.onnx" ]]; then
            ejecutar sudo install -d -m 0755 "$voz"
            sudo curl -fsSL -o "$voz/es_ES-sharvard-medium.onnx" "$base/es_ES-sharvard-medium.onnx" \
                && sudo curl -fsSL -o "$voz/es_ES-sharvard-medium.onnx.json" "$base/es_ES-sharvard-medium.onnx.json" \
                || { sudo rm -f "$voz"/es_ES-sharvard-medium.onnx*; aviso "No se pudo descargar la voz (se puede repetir luego)."; }
        fi
    fi
    if [[ "${MODO_SIMULAR:-0}" == "0" ]]; then
        # que arranque solo al entrar (y la isla lo vuelve a arrancar si se para)
        mkdir -p "$HOME/.config/autostart"
        cp "$AURORA_SRC/aplicaciones/aurora-oyente.desktop" "$HOME/.config/autostart/aurora-oyente.desktop"
        pkill -f "/usr/local/share/aurora/oyente/oyente.py" 2>/dev/null || true; sleep 0.5
        if [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]] || pgrep -u "$USER" -x plasmashell >/dev/null 2>&1; then
            (setsid aurora-oyente >/dev/null 2>&1 &) ; ok "Oye Auraxia escuchando su nombre (puntito cian en la isla)"
        fi
    fi

    # teclado virtual (ydotoold), solo para tu usuario
    if existe_comando ydotoold || [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        local yd; yd="$(command -v ydotoold || echo /usr/bin/ydotoold)"
        if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
            ejecutar "crear /etc/systemd/system/aurora-ydotoold.service"
        else
            printf '%s\n' '[Unit]' 'Description=Teclado virtual de Aurora (dictado y control del PC)' '' \
                '[Service]' "ExecStart=$yd --socket-path=/run/aurora-ydotool.sock --socket-own=$(id -u):$(id -g) --socket-perm=0600" \
                'Restart=on-failure' '' '[Install]' 'WantedBy=multi-user.target' \
                | sudo tee /etc/systemd/system/aurora-ydotoold.service >/dev/null
        fi
        ejecutar sudo systemctl daemon-reload
        ejecutar sudo systemctl enable --now aurora-ydotoold.service || aviso "No se pudo arrancar el teclado virtual."
    else
        aviso "Falta ydotool: el dictado dejará el texto copiado para pegarlo con Ctrl+V."
    fi
}

# Traductor de Aurora: modelos pequeños de Argos Translate (CTranslate2, en el procesador, ~100 MB
# cada idioma) en /usr/local/share/aurora/traductor-modelos/<origen>_<destino>. Y para Auraxia
# tutora, el modelo de «embeddings» de Ollama (buscar en tus apuntes por significado).
_aurora_traductor_y_tutora() {
    local py="$AURORA_DST/venv/bin/python3" dir=/usr/local/share/aurora/traductor-modelos
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "pip install ctranslate2 sentencepiece; descargar modelos de traducción en $dir"
        ejecutar "ollama pull qwen3-embedding:0.6b"
        return 0
    fi
    if ! "$py" -c "import ctranslate2, sentencepiece" 2>/dev/null; then
        info "Traductor: instalando el motor de traducción (sin internet una vez instalado)..."
        ejecutar sudo "$AURORA_DST/venv/bin/pip" install --quiet ctranslate2 sentencepiece \
            || aviso "No se pudo instalar el traductor (Super+T usará la IA local)."
    fi
    ejecutar sudo install -d -m 0755 "$dir"
    local indice par url tmp
    indice="$(curl -fsSL https://raw.githubusercontent.com/argosopentech/argospm-index/main/index.json 2>/dev/null || true)"
    for par in en_es es_en fr_en de_en it_en pt_en pt_es; do
        if ls "$dir/$par"/*/model/model.bin >/dev/null 2>&1; then
            continue
        fi
        url="$(printf '%s' "$indice" | python3 -c "import json,sys
o,d='$par'.split('_')
for p in json.load(sys.stdin):
    if p.get('from_code')==o and p.get('to_code')==d:
        print(next(l for l in p['links'] if l.startswith('http'))); break" 2>/dev/null || true)"
        [[ -z "$url" ]] && { aviso "Traductor: no encuentro el idioma $par (se puede repetir luego)."; continue; }
        info "Traductor: descargando ${par/_/ → } (~100 MB)..."
        tmp="$(mktemp --suffix=.zip)"
        if curl -fsSL -o "$tmp" "$url"; then
            sudo rm -rf "$dir/$par" && sudo install -d -m 0755 "$dir/$par" \
                && sudo python3 -c "import zipfile,sys; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" "$tmp" "$dir/$par" \
                || aviso "Traductor: no se pudo descomprimir $par."
        else
            aviso "Traductor: no se pudo descargar $par (se puede repetir luego)."
        fi
        rm -f "$tmp"
    done
    sudo chmod -R a+rX "$dir"
    ls "$dir"/en_es/*/model/model.bin >/dev/null 2>&1 && ok "Traductor listo: selecciona un texto y pulsa Super+T"
    if existe_comando ollama; then
        if ollama list 2>/dev/null | grep -q "^qwen3-embedding:0.6b"; then
            ok "Auraxia tutora: buscador de apuntes listo"
        else
            info "Auraxia tutora: descargando el buscador de apuntes (qwen3-embedding, ~640 MB)..."
            ollama pull qwen3-embedding:0.6b >/dev/null 2>&1 && ok "Auraxia tutora: buscador de apuntes listo" \
                || aviso "Sin el buscador por significado: la tutora buscará por palabras."
        fi
    fi
}

# Deja preparado que la disposición se aplique sola la próxima vez que entres
# Reinicia plasmashell (barra, dock y escritorio) y espera a que vuelva
_aurora_reiniciar_escritorio() {
    # Plasma guarda el tamaño y la posición de las barras unos segundos después de crearlas:
    # si se reinicia antes, se pierden (barra gruesa y dock pequeño)
    sleep 6
    if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
        systemctl --user restart plasma-plasmashell.service
    else
        setsid plasmashell --replace >/dev/null 2>&1 < /dev/null &
    fi
    local i
    for i in $(seq 30); do
        sleep 1
        qdbus6 org.kde.plasmashell /PlasmaShell >/dev/null 2>&1 && break
    done
    sleep 3
}

_aurora_disposicion_al_entrar() {
    local js="$1" auto="$HOME/.config/autostart/aurora-disposicion.desktop"
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "crear $auto (aplica el escritorio al entrar y se borra solo)"
        return 0
    fi
    mkdir -p "$(dirname "$auto")"
    cat >"$auto" <<FIN
[Desktop Entry]
Type=Application
Name=Aurora: primera configuración
Exec=/usr/local/bin/aurora-disposicion
X-KDE-autostart-phase=2
NoDisplay=true
FIN
}
