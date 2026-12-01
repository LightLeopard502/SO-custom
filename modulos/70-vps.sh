#!/usr/bin/env bash
# DESCRIPCIÓN: SSH y Docker remoto para gestionar tu VPS (donde irá n8n)
# =============================================================================
#  Módulo 70 — Herramientas para tu VPS
#  n8n NO se instala en este PC: vivirá en un VPS (servidor en Internet) para
#  que tus automatizaciones estén siempre encendidas. Este módulo prepara tu
#  PC para manejar ese VPS cómodamente:
#  - Cliente SSH, rsync y sshfs (conectarte, copiar archivos, montar carpetas).
#  - Una llave SSH (para entrar al VPS sin escribir contraseña, y más seguro).
#  - Opcional: un acceso directo "vps" en ~/.ssh/config, para entrar con
#        ssh vps
#  - Opcional: un "contexto" de Docker, para controlar el Docker del VPS
#    desde tu PC con:
#        docker --context vps ps
# =============================================================================

modulo_vps() {
    titulo "Herramientas para gestionar tu VPS"

    instalar_apt openssh-client rsync sshfs

    # --- Llave SSH ---
    local llave="$HOME/.ssh/id_ed25519"
    if [[ -f "$llave" ]]; then
        ok "Ya tienes una llave SSH ($llave.pub)"
    elif preguntar "¿Crear una llave SSH para conectarte a tu VPS y a GitHub?" s; then
        ejecutar mkdir -p "$HOME/.ssh"
        ejecutar chmod 700 "$HOME/.ssh"
        # Sin contraseña en la llave para que sea sencillo; se puede añadir luego
        # con:  ssh-keygen -p -f ~/.ssh/id_ed25519
        ejecutar ssh-keygen -t ed25519 -N "" -C "$USER@$(hostname)" -f "$llave"
        ok "Llave creada. Tu llave PÚBLICA (la que se puede compartir) está en $llave.pub"
    else
        saltado "Llave SSH"
    fi

    # --- Configurar el acceso al VPS (opcional, se puede hacer más tarde) ---
    if grep -qsE '^Host vps$' "$HOME/.ssh/config"; then
        ok "El acceso directo 'ssh vps' ya está configurado"
    elif [[ "$MODO_SI" == "0" && "$MODO_SIMULAR" == "0" ]] && \
         preguntar "¿Configurar ya los datos de tu VPS? (si aún no lo tienes, di que no; puedes volver a ejecutar: ./instalar.sh --solo vps)" n; then
        local ip usuario
        read -r -p "    IP o dominio del VPS: " ip </dev/tty
        read -r -p "    Usuario del VPS [root]: " usuario </dev/tty
        usuario="${usuario:-root}"
        if [[ -n "$ip" ]]; then
            {
                echo ""
                echo "# Añadido por SO-custom: tu VPS (n8n y automatizaciones)"
                echo "Host vps"
                echo "    HostName $ip"
                echo "    User $usuario"
                echo "    IdentityFile $llave"
                echo "    ServerAliveInterval 60"
            } >>"$HOME/.ssh/config"
            chmod 600 "$HOME/.ssh/config"
            ok "Listo. Ahora puedes entrar con:  ssh vps"
            info "Para copiar tu llave al VPS (te pedirá su contraseña una vez):  ssh-copy-id vps"
        fi
    else
        saltado "Datos del VPS (para hacerlo luego: ./instalar.sh --solo vps)"
    fi

    # --- Contexto de Docker apuntando al VPS ---
    if grep -qsE '^Host vps$' "$HOME/.ssh/config" && existe_comando docker; then
        if docker context inspect vps >/dev/null 2>&1; then
            ok "Contexto de Docker 'vps' ya creado"
        else
            ejecutar docker context create vps --docker "host=ssh://vps" --description "Docker de mi VPS"
            ok "Ya puedes usar:  docker --context vps ps"
        fi
    fi
}
