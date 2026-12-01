#!/usr/bin/env bash
# DESCRIPCIÓN: Actualiza el sistema e instala utilidades básicas
# =============================================================================
#  Módulo 00 — Sistema base
#  - Actualiza todos los paquetes del sistema.
#  - Activa los repositorios "universe" y "multiverse" de Ubuntu (Steam y
#    otros programas viven ahí).
#  - Activa la arquitectura de 32 bits (i386), que necesitan Wine y Steam.
#  - Instala utilidades básicas que usan los demás módulos.
# =============================================================================

modulo_sistema() {
    titulo "Sistema base"

    # Repositorios extra de Ubuntu (si ya están activos, no pasa nada)
    if ! grep -rqsE '^(Components:.*multiverse|deb .*multiverse)' /etc/apt/sources.list /etc/apt/sources.list.d/; then
        info "Activando repositorios universe y multiverse..."
        ejecutar sudo add-apt-repository -y universe
        ejecutar sudo add-apt-repository -y multiverse
        apt_marcar_cambios
    else
        ok "Repositorios universe/multiverse ya activos"
    fi

    # Soporte de 32 bits (Wine y Steam lo necesitan)
    if dpkg --print-foreign-architectures | grep -qx i386; then
        ok "Soporte de 32 bits (i386) ya activo"
    else
        info "Activando soporte de programas de 32 bits (para Wine y Steam)..."
        ejecutar sudo dpkg --add-architecture i386
        apt_marcar_cambios
    fi

    # Actualizar el sistema
    _apt_actualizar_si_hace_falta
    if preguntar "¿Actualizar ahora todos los paquetes del sistema? (recomendado)" s; then
        ejecutar sudo DEBIAN_FRONTEND=noninteractive apt-get -y full-upgrade
    else
        saltado "Actualización del sistema"
    fi

    # Utilidades básicas
    #  curl/wget/gpg: descargar cosas y verificar firmas
    #  build-essential: compilar (lo piden algunas librerías de Python/Node)
    #  htop/nvtop: ver el uso de CPU/RAM y de la tarjeta gráfica
    #  software-properties-common: para gestionar repositorios
    instalar_apt curl wget gpg ca-certificates software-properties-common \
                 apt-transport-https build-essential unzip p7zip-full \
                 htop nvtop pciutils
}
