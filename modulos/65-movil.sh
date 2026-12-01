#!/usr/bin/env bash
# DESCRIPCIÓN: Mi móvil: ver y manejar tu Android en el PC (scrcpy) + KDE Connect
# =============================================================================
#  Módulo 65 — Móvil
#  - «Mi móvil» (aurora-movil, va con la interfaz): la pantalla de tu móvil en una
#    ventana del PC, con sus apps, manejándolo con el ratón y el teclado y con el
#    sonido del móvil por el PC. Usa scrcpy (libre, de Genymobile).
#    Sin cable: «Depuración inalámbrica» de Android 11+ (emparejar una vez con QR;
#    después el PC encuentra el móvil solo en la red con mDNS/avahi).
#    Con cable USB: máxima calidad, y además carga el móvil.
#  - KDE Connect (complemento): avisos del móvil en el PC, enviar archivos,
#    portapapeles compartido y usar el móvil como ratón o mando a distancia.
#    En el móvil: app «KDE Connect» (Google Play o Galaxy Store).
#
#  Fuentes: https://github.com/Genymobile/scrcpy  ·  https://kdeconnect.kde.org
# =============================================================================

modulo_movil() {
    titulo "Mi móvil (ver y manejar tu Android en el PC)"

    if preguntar "¿Instalar «Mi móvil» para ver y manejar tu móvil desde el PC?" s; then
        # scrcpy: la pantalla y el control · adb: hablar con el móvil (trae las reglas USB)
        # avahi-utils: encontrar el móvil en la red sin cable · python3-qrcode: el código QR del asistente
        instalar_apt scrcpy adb avahi-utils avahi-daemon python3-qrcode
        if existe_comando systemctl && [[ "${MODO_SIMULAR:-0}" == "0" ]]; then
            sudo systemctl enable --now avahi-daemon >/dev/null 2>&1 || true
        fi
        if existe_comando scrcpy || [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
            ok "Mi móvil listo: pulsa «Mi móvil» en el dock (la primera vez te guía un asistente)"
        else
            aviso "No se pudo instalar scrcpy; «Mi móvil» te dirá cómo instalarlo"
        fi
    else
        saltado "Mi móvil"
    fi

    if preguntar "¿Instalar KDE Connect (avisos del móvil, archivos y portapapeles)?" s; then
        instalar_apt kdeconnect
    else
        saltado "KDE Connect"
    fi

    # Si algún día activas el cortafuegos (ufw), que no bloquee al móvil
    if existe_comando ufw && sudo ufw status 2>/dev/null | grep -q "Status: active"; then
        ejecutar sudo ufw allow 1714:1764/udp comment "KDE Connect" >/dev/null
        ejecutar sudo ufw allow 1714:1764/tcp comment "KDE Connect" >/dev/null
        ejecutar sudo ufw allow 5353/udp comment "mDNS (Mi móvil)" >/dev/null
        ok "Cortafuegos: abiertos KDE Connect y la búsqueda del móvil en la red"
    fi
}
