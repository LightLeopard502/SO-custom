#!/usr/bin/env bash
# DESCRIPCIÓN: Ajustes de fluidez (memoria comprimida, arranque rápido, menos procesos)
# =============================================================================
#  Módulo 80 — Rendimiento
#  Todo lo hace el comando «aurora-rendimiento» (va con la interfaz Aurora):
#     aurora-rendimiento estado | aplicar | quitar
#  Se puede deshacer en cualquier momento con:  aurora-rendimiento quitar
# =============================================================================

modulo_rendimiento() {
    titulo "Rendimiento y fluidez"
    local cmd="$RAIZ/interfaz/bin/aurora-rendimiento"
    info "Memoria comprimida (zram), vigilante para que no se congele, arranque más rápido, menos procesos,"
    info "procesador en modo rendimiento y juegos con la menor latencia."
    if ! preguntar "¿Aplicar los ajustes de rendimiento? (se pueden quitar luego con: aurora-rendimiento quitar)" s; then
        saltado "Ajustes de rendimiento"
        return 0
    fi
    ejecutar "$cmd" aplicar
    ok "Ajustes de rendimiento puestos. Para quitarlos: aurora-rendimiento quitar"
}
