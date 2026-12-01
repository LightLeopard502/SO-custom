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
}
