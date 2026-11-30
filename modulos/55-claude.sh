#!/usr/bin/env bash
# DESCRIPCIÓN: Claude Desktop (beta oficial para Linux) y Claude Code
# =============================================================================
#  Módulo 55 — Claude
#  - Claude Desktop: la app oficial de Claude (chat, Claude Code y Cowork).
#    En Linux está en BETA oficial (Ubuntu y Debian). Se instala desde el
#    repositorio oficial de Anthropic (downloads.claude.ai), así se actualiza
#    con el resto del sistema (sudo apt upgrade).
#    Limitaciones de la beta en Linux: todavía no tiene "uso del ordenador"
#    (computer use) ni dictado por voz.
#  - Cowork en Linux usa una pequeña máquina virtual, por eso necesita que tu
#    usuario esté en el grupo "kvm".
#  - Claude Code: Claude en la terminal, para programar y automatizar.
#    También desde el repositorio oficial de Anthropic.
#
#  Fuentes oficiales:
#    https://support.claude.com/en/articles/10065433-install-claude-desktop
#    https://code.claude.com/docs/en/setup
# =============================================================================

modulo_claude() {
    titulo "Claude (Desktop + Code)"

    # --- Claude Desktop (beta) ---
    if paquete_instalado claude-desktop; then
        ok "Claude Desktop ya instalado"
    elif preguntar "¿Instalar Claude Desktop? (app oficial, en beta para Linux)" s; then
        anadir_repo_apt claude-desktop \
            "https://downloads.claude.ai/claude-desktop/key.asc" \
            "https://downloads.claude.ai/claude-desktop/apt/stable stable main"
        instalar_apt claude-desktop
    else
        saltado "Claude Desktop"
    fi

    # Cowork necesita KVM (virtualización). En una máquina virtual puede no estar disponible.
    if paquete_instalado claude-desktop || [[ "$MODO_SIMULAR" == "1" ]]; then
        if id -nG "$USER" | tr ' ' '\n' | grep -qx kvm; then
            ok "Tu usuario ya está en el grupo kvm (necesario para Cowork)"
        elif [[ ! -e /dev/kvm ]]; then
            aviso "Este equipo no tiene KVM activo (normal en una máquina virtual). Cowork no funcionará aquí, el chat sí."
            aviso "En tu PC real: activa la virtualización (VT-x / AMD-V / SVM) en la BIOS si Cowork no arranca."
        elif preguntar "¿Activar Cowork? (añade tu usuario al grupo kvm)" s; then
            ejecutar sudo usermod -aG kvm "$USER"
            pedir_reinicio
        else
            saltado "Grupo kvm para Cowork"
        fi
    fi

    # --- Claude Code (terminal) ---
    if existe_comando claude; then
        ok "Claude Code ya instalado"
    elif preguntar "¿Instalar Claude Code (Claude en la terminal)?" s; then
        anadir_repo_apt claude-code \
            "https://downloads.claude.ai/keys/claude-code.asc" \
            "https://downloads.claude.ai/claude-code/apt/stable stable main"
        instalar_apt claude-code
    else
        saltado "Claude Code"
    fi

    info "Para abrir Claude: búscalo en el menú de aplicaciones o escribe  claude-desktop"
    info "Para Claude Code: abre una terminal y escribe  claude"
}
