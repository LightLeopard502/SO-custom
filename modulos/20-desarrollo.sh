#!/usr/bin/env bash
# DESCRIPCIÓN: Git, Python, Node.js y Visual Studio Code
# =============================================================================
#  Módulo 20 — Herramientas de programación
#  - Git: control de versiones (lo que usa GitHub).
#  - Python 3 + venv + pipx: para scripts y automatizaciones.
#  - Node.js (versión LTS, desde el repositorio oficial de NodeSource).
#  - Visual Studio Code (desde el repositorio oficial de Microsoft, así
#    se actualiza solo con el resto del sistema).
# =============================================================================

# Versión principal de Node.js. 24 es la LTS (soporte largo) actual.
NODE_VERSION_PRINCIPAL="${NODE_VERSION_PRINCIPAL:-24}"

modulo_desarrollo() {
    titulo "Herramientas de programación"

    # --- Git y Python ---
    instalar_apt git git-lfs python3 python3-venv python3-pip pipx

    # Configurar Git con tu nombre y correo (solo si no está ya configurado)
    if [[ -z "$(git config --global user.name 2>/dev/null || true)" ]]; then
        if preguntar "¿Configurar ahora tu nombre y correo para Git?" s && [[ "$MODO_SI" == "0" && "$MODO_SIMULAR" == "0" ]]; then
            local nombre correo
            read -r -p "    Tu nombre (como saldrá en GitHub): " nombre </dev/tty
            read -r -p "    Tu correo de GitHub: " correo </dev/tty
            [[ -n "$nombre" ]] && git config --global user.name "$nombre"
            [[ -n "$correo" ]] && git config --global user.email "$correo"
            git config --global init.defaultBranch main
            ok "Git configurado"
        else
            saltado "Configuración de Git (puedes hacerlo luego con: git config --global user.name \"Tu nombre\")"
        fi
    else
        ok "Git ya configurado para: $(git config --global user.name)"
    fi

    # --- Node.js ---
    if existe_comando node && [[ "$(node -v | tr -dc '0-9.' | cut -d. -f1)" -ge "$NODE_VERSION_PRINCIPAL" ]]; then
        ok "Node.js ya instalado ($(node -v))"
    else
        anadir_repo_apt nodesource \
            "https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key" \
            "https://deb.nodesource.com/node_${NODE_VERSION_PRINCIPAL}.x nodistro main"
        instalar_apt nodejs
    fi

    # --- Visual Studio Code ---
    if existe_comando code; then
        ok "Visual Studio Code ya instalado"
    elif preguntar "¿Instalar Visual Studio Code?" s; then
        # Le decimos al paquete que NO añada él su propio repositorio
        # (ya lo añadimos nosotros; así no se duplica).
        if [[ "$MODO_SIMULAR" == "0" ]]; then
            echo "code code/add-microsoft-repo boolean false" | sudo debconf-set-selections
        fi
        anadir_repo_apt vscode \
            "https://packages.microsoft.com/keys/microsoft.asc" \
            "https://packages.microsoft.com/repos/code stable main"
        instalar_apt code
    else
        saltado "Visual Studio Code"
    fi
}
