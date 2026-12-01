#!/usr/bin/env bash
# DESCRIPCIÓN: Apps de Windows (.exe): Wine, Bottles y ProtonUp-Qt
# =============================================================================
#  Módulo 60 — Compatibilidad con programas de Windows
#  - Wine: permite abrir muchos programas .exe de Windows en Linux.
#    Con esto puedes hacer doble clic en un .exe y se abre.
#  - Winetricks: instala piezas que piden algunos programas (fuentes, .NET...).
#  - Bottles: app con ventanas para instalar programas de Windows de forma
#    ordenada, cada uno en su "botella" separada. Es lo más fácil de usar.
#  - ProtonUp-Qt: descarga versiones mejoradas de Proton (lo que usa Steam
#    para los juegos de Windows).
# =============================================================================

modulo_windows() {
    titulo "Programas de Windows (.exe)"

    # Wine necesita la arquitectura de 32 bits (la activa el módulo "sistema")
    if ! dpkg --print-foreign-architectures | grep -qx i386; then
        info "Activando soporte de 32 bits..."
        ejecutar sudo dpkg --add-architecture i386
        apt_marcar_cambios
    fi

    if existe_comando wine; then
        ok "Wine ya instalado ($(wine --version 2>/dev/null))"
    elif preguntar "¿Instalar Wine (para abrir programas .exe)?" s; then
        instalar_apt wine wine64 wine32:i386 winetricks
    else
        saltado "Wine"
    fi

    instalar_flatpak com.usebottles.bottles "Bottles"
    instalar_flatpak net.davidotek.pupgui2 "ProtonUp-Qt"

    info "Para juegos de Windows en Steam: Steam > Ajustes > Compatibilidad > activar Steam Play (Proton)."
}
