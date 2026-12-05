#!/usr/bin/env bash
# DESCRIPCIÓN: Flatpak/Flathub, navegador, ofimática, reproductor y Steam
# =============================================================================
#  Módulo 50 — Aplicaciones de serie
#  - Flatpak + Flathub: la "tienda" de apps más grande de Linux. Se integra
#    con Discover (la tienda de KDE).
#  - Navegador: Google Chrome (de serie, el navegador principal y del dock)
#    + Firefox (ya viene en Kubuntu, se queda como alternativa).
#  - Ofimática: LibreOffice en español (Word/Excel/PowerPoint compatibles).
#  - Reproductor: VLC (reproduce prácticamente cualquier vídeo o audio).
#  - Música: Spotify de serie (Flathub, oficial) y en el dock como app de música.
#  - Steam: juegos (incluye Proton para juegos de Windows).
# =============================================================================

modulo_apps() {
    titulo "Aplicaciones de serie"

    # --- Flatpak y Flathub ---
    asegurar_flathub

    # --- Navegador ---
    if existe_comando firefox; then
        ok "Firefox ya instalado"
    else
        instalar_apt firefox
    fi
    if existe_comando google-chrome-stable || existe_comando google-chrome; then
        ok "Google Chrome ya instalado"
    else
        info "Instalando Google Chrome (repositorio oficial de Google, se actualiza solo)"
        anadir_repo_apt google-chrome \
            "https://dl.google.com/linux/linux_signing_key.pub" \
            "https://dl.google.com/linux/chrome/deb/ stable main"
        instalar_apt google-chrome-stable
    fi
    # Chrome como navegador predeterminado (los enlaces se abren en Chrome)
    if [[ "$MODO_SIMULAR" == "1" ]]; then
        info "[simulación] Chrome quedaría como navegador predeterminado"
    elif existe_comando xdg-settings && [[ -f /usr/share/applications/google-chrome.desktop ]]; then
        if xdg-settings set default-web-browser google-chrome.desktop 2>/dev/null; then
            ok "Google Chrome es el navegador predeterminado"
        else
            aviso "No se pudo poner Chrome como predeterminado (hazlo en Ajustes → Aplicaciones predeterminadas)"
        fi
    fi

    # --- Ofimática y reproductor ---
    instalar_apt libreoffice libreoffice-l10n-es libreoffice-help-es hunspell-es vlc

    # --- Spotify (versión oficial de Flathub: se actualiza sola) ---
    instalar_flatpak com.spotify.Client "Spotify"

    # --- Dropbox (app oficial de dropbox.com; Maestral, la alternativa libre, se abandonó en 2026) ---
    # El acceso «Dropbox» y su arranque los pone la interfaz (aurora-dropbox): la primera vez que
    # lo abres descarga la app oficial y te pide entrar en tu cuenta. Aquí se deja descargada ya.
    if [[ -x "$HOME/.dropbox-dist/dropboxd" ]]; then
        ok "Dropbox ya instalado"
    elif preguntar "¿Instalar Dropbox (app oficial)?" s; then
        if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
            ejecutar "descargar https://www.dropbox.com/download?plat=lnx.x86_64 en ~/.dropbox-dist"
        else
            local tmp; tmp="$(mktemp -d)"
            if curl -fsSL "https://www.dropbox.com/download?plat=lnx.x86_64" | tar xz -C "$tmp" \
               && [[ -x "$tmp/.dropbox-dist/dropboxd" ]]; then
                rm -rf "$HOME/.dropbox-dist"; mv "$tmp/.dropbox-dist" "$HOME/.dropbox-dist"
                ok "Dropbox descargado. Ábrelo desde Aplicaciones → Dropbox para entrar en tu cuenta."
            else
                aviso "No se pudo descargar Dropbox ahora; se descargará la primera vez que lo abras."
            fi
            rm -rf "$tmp"
        fi
    else
        saltado "Dropbox"
    fi

    # --- Contraseñas (la app es de la interfaz: aurora-contrasenas) ---
    # Cifrado: pykeepass (archivo KDBX de KeePass, solo en tu PC). Rellenar en Chrome: KeePassXC
    # (libre y auditado) con su extensión oficial, que se instala sola por política de Chrome.
    instalar_apt keepassxc python3-argon2 python3-lxml
    if ! python3 -c "import pykeepass" 2>/dev/null; then
        instalar_apt python3-pykeepass || true
        if ! python3 -c "import pykeepass" 2>/dev/null && [[ "${MODO_SIMULAR:-0}" == "0" ]]; then
            pip3 install --user --break-system-packages -q pykeepass || aviso "No se pudo instalar pykeepass (Contraseñas no abrirá)"
        fi
    fi
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "crear /etc/opt/chrome/policies/managed/aurora-contrasenas.json"
    else
        sudo install -d -m 0755 /etc/opt/chrome/policies/managed
        # extensión KeePassXC-Browser (id oficial de la Chrome Web Store) y sin el guardado de
        # contraseñas de Chrome, para que no pregunten los dos a la vez
        printf '%s\n' '{' \
            '  "ExtensionInstallForcelist": ["oboonakemofpalcgghocfoadofidjkkk;https://clients2.google.com/service/update2/crx"],' \
            '  "PasswordManagerEnabled": false' '}' \
            | sudo tee /etc/opt/chrome/policies/managed/aurora-contrasenas.json >/dev/null
        ok "Contraseñas: extensión de Chrome lista (se activa al abrir Chrome)"
    fi

    # --- Steam ---
    if paquete_instalado steam-installer || paquete_instalado steam-launcher || existe_comando steam; then
        ok "Steam ya instalado"
    elif preguntar "¿Instalar Steam?" s; then
        # Steam pide aceptar su licencia al instalarse; la aceptamos aquí
        # para que la instalación no se quede parada esperando.
        if [[ "$MODO_SIMULAR" == "0" ]]; then
            echo "steam steam/question select I AGREE" | sudo debconf-set-selections
            echo "steam steam/license note ''" | sudo debconf-set-selections
        fi
        instalar_apt steam-installer
    else
        saltado "Steam"
    fi

    # --- Modo juego: GameMode + MangoHud al abrir Steam ---
    if paquete_instalado steam-installer || paquete_instalado steam-launcher || existe_comando steam \
        || [[ "$MODO_SIMULAR" == "1" ]]; then
        if preguntar "¿Activar el modo juego (máximo rendimiento al abrir Steam y FPS con Mayús dcha + F12)?" s; then
            instalar_apt gamemode mangohud
            ejecutar sudo install -m 0755 "$RAIZ/interfaz/bin/aurora-juego" /usr/local/bin/aurora-juego
            ejecutar /usr/local/bin/aurora-juego preparar
            # El icono de Steam abre Steam a través de aurora-juego (copia en /usr/local, que se lee antes)
            if [[ -f /usr/share/applications/steam.desktop || "$MODO_SIMULAR" == "1" ]]; then
                ejecutar sudo install -d -m 0755 /usr/local/share/applications
                ejecutar sudo sh -c "sed -E 's#^Exec=(/usr/games/)?steam#Exec=/usr/local/bin/aurora-juego#' \
                    /usr/share/applications/steam.desktop > /usr/local/share/applications/steam.desktop"
            fi
            ok "Modo juego listo: se activa solo al abrir Steam"
        else
            saltado "Modo juego"
        fi
    fi

    # --- OBS Studio: grabar la pantalla con la gráfica (NVENC) ---
    if flatpak_instalado com.obsproject.Studio || existe_comando obs; then
        ok "OBS Studio ya instalado"
    elif preguntar "¿Instalar OBS Studio (grabar la pantalla con la gráfica, para vídeos de demo)?" s; then
        # El de Flathub trae NVENC y la captura de pantalla de Wayland listas
        asegurar_flathub
        instalar_flatpak com.obsproject.Studio
    else
        saltado "OBS Studio"
    fi
    if flatpak_instalado com.obsproject.Studio || [[ "$MODO_SIMULAR" == "1" ]]; then
        ejecutar "$RAIZ/interfaz/bin/aurora-obs" preparar
    fi
}
