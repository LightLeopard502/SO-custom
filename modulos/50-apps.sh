#!/usr/bin/env bash
# DESCRIPCIÓN: Flatpak/Flathub, navegador, ofimática, reproductor y Steam
# =============================================================================
#  Módulo 50 — Aplicaciones de serie
#  - Flatpak + Flathub: la "tienda" de apps más grande de Linux. Se integra
#    con Discover (la tienda de KDE).
#  - Navegador: Firefox (ya viene en Kubuntu) + Google Chrome opcional.
#  - Ofimática: LibreOffice en español (Word/Excel/PowerPoint compatibles).
#  - Reproductor: VLC (reproduce prácticamente cualquier vídeo o audio).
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
    elif preguntar "¿Instalar también Google Chrome? (repositorio oficial de Google)" n; then
        anadir_repo_apt google-chrome \
            "https://dl.google.com/linux/linux_signing_key.pub" \
            "https://dl.google.com/linux/chrome/deb/ stable main"
        instalar_apt google-chrome-stable
    else
        saltado "Google Chrome"
    fi

    # --- Ofimática y reproductor ---
    instalar_apt libreoffice libreoffice-l10n-es libreoffice-help-es hunspell-es vlc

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
