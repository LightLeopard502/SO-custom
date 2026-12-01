#!/usr/bin/env bash
# DESCRIPCIÓN: Docker (contenedores) desde el repositorio oficial
# =============================================================================
#  Módulo 30 — Docker
#  - Instala Docker Engine + Docker Compose desde el repositorio oficial de
#    Docker (más nuevo que el de Ubuntu).
#  - Te añade al grupo "docker" para usarlo sin escribir sudo
#    (se aplica al cerrar sesión o reiniciar).
#  - El mismo comando "docker" sirve para manejar el Docker de tu VPS
#    (ver módulo "vps").
# =============================================================================

modulo_docker() {
    titulo "Docker"

    if existe_comando docker && paquete_instalado docker-ce; then
        ok "Docker ya instalado ($(docker --version 2>/dev/null | cut -d, -f1))"
    elif preguntar "¿Instalar Docker? (añade el repositorio oficial de Docker)" s; then
        # Quitar paquetes antiguos/no oficiales que chocan con los oficiales
        local viejo
        for viejo in docker.io docker-doc docker-compose podman-docker containerd runc; do
            if paquete_instalado "$viejo"; then
                ejecutar sudo apt-get remove -y "$viejo"
            fi
        done

        # shellcheck disable=SC1091
        local codename; codename="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")"
        anadir_repo_apt docker \
            "https://download.docker.com/linux/ubuntu/gpg" \
            "https://download.docker.com/linux/ubuntu ${codename} stable"
        instalar_apt docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    else
        saltado "Docker"
        return 0
    fi

    # Usar docker sin sudo
    if id -nG "$USER" | tr ' ' '\n' | grep -qx docker; then
        ok "Tu usuario ya está en el grupo docker"
    else
        info "Añadiendo tu usuario al grupo docker (para no tener que usar sudo)..."
        ejecutar sudo usermod -aG docker "$USER"
        pedir_reinicio
    fi
}
