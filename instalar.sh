#!/usr/bin/env bash
# =============================================================================
#  SO-custom — Script de instalación (versión 0.1)
# =============================================================================
#  Convierte un Kubuntu recién instalado en el entorno de trabajo de SO-custom:
#  drivers de NVIDIA, herramientas de programación, IA local, apps de Windows,
#  juegos, apps de serie y herramientas para gestionar un VPS.
#
#  Cómo se usa (desde la carpeta del proyecto):
#      ./instalar.sh                 -> instala todo, preguntando antes de cada cosa grande
#      ./instalar.sh --simular       -> enseña lo que haría SIN tocar nada (para probar)
#      ./instalar.sh --lista         -> enseña los módulos disponibles
#      ./instalar.sh --solo docker   -> instala solo ese módulo (o varios: --solo ia,apps)
#      ./instalar.sh --si            -> responde "sí" automáticamente a las preguntas
#      ./instalar.sh --ayuda         -> muestra esta ayuda
#
#  Es seguro ejecutarlo varias veces: lo que ya está instalado se salta.
#
#  La parte visual «Aurora» (dock, barra superior, Auraxia...) está en
#  modulos/90-interfaz.sh y necesita Kubuntu 26.04 (KDE Plasma 6).
# =============================================================================

set -Eeuo pipefail

# Carpeta donde está este script (para encontrar lib/ y modulos/)
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="0.1"

# shellcheck source=lib/comun.sh
source "$RAIZ/lib/comun.sh"

# --- Opciones por defecto ------------------------------------------------------
MODO_SI=0
MODO_SIMULAR=0
SOLO=""

mostrar_ayuda() {
    sed -n '3,20p' "$0" | sed 's/^#  \{0,1\}//'
}

listar_modulos() {
    echo "Módulos disponibles (se ejecutan en este orden):"
    local m nombre desc
    for m in "$RAIZ"/modulos/[0-9][0-9]-*.sh; do
        nombre="$(basename "$m" .sh)"; nombre="${nombre#*-}"
        desc="$(grep -m1 '^# DESCRIPCIÓN:' "$m" | sed 's/^# DESCRIPCIÓN: *//')"
        printf '  %-12s %s\n' "$nombre" "$desc"
    done
}

# --- Leer las opciones que se pasan al script ------------------------------------
while [[ $# -gt 0 ]]; do
    case "$1" in
        --si|-y)        MODO_SI=1 ;;
        --simular|-n)   MODO_SIMULAR=1 ;;
        --solo)         SOLO="${2:-}"; shift ;;
        --solo=*)       SOLO="${1#*=}" ;;
        --lista)        listar_modulos; exit 0 ;;
        --ayuda|-h|--help) mostrar_ayuda; exit 0 ;;
        *) error "Opción desconocida: $1"; mostrar_ayuda; exit 1 ;;
    esac
    shift
done
export MODO_SI MODO_SIMULAR

# --- Registro: todo lo que pasa se guarda en un archivo -------------------------
DIR_REGISTRO="${XDG_STATE_HOME:-$HOME/.local/state}/so-custom"
mkdir -p "$DIR_REGISTRO"
REGISTRO="$DIR_REGISTRO/instalacion-$(date +%Y%m%d-%H%M%S).log"
export REGISTRO
REINICIO_ARCHIVO="$REGISTRO.reinicio"
export REINICIO_ARCHIVO

# Si algo falla, explicamos dónde mirar en vez de dejar un error críptico
AVISO_FALLO='error "Algo ha fallado en la línea $LINENO. Revisa el registro: $REGISTRO"'
trap "$AVISO_FALLO" ERR

# --- Comprobaciones de seguridad antes de empezar --------------------------------
comprobaciones_iniciales() {
    titulo "SO-custom v$VERSION — comprobaciones iniciales"

    # 1) No ejecutar como root: el script usa sudo solo cuando hace falta,
    #    así las cosas del usuario (llaves SSH, entorno de Python...) quedan a su nombre.
    if [[ $EUID -eq 0 ]]; then
        error "No ejecutes este script con sudo ni como root."
        error "Ejecútalo como tu usuario normal:  ./instalar.sh  (te pedirá la contraseña cuando haga falta)"
        exit 1
    fi

    # 2) Comprobar que es Ubuntu/Kubuntu
    # shellcheck disable=SC1091
    source /etc/os-release
    if [[ "${ID:-}" != "ubuntu" && "${ID_LIKE:-}" != *ubuntu* ]]; then
        error "Este script está pensado para Kubuntu (detectado: ${PRETTY_NAME:-desconocido})."
        exit 1
    fi
    ok "Sistema: $PRETTY_NAME"
    case "${VERSION_ID:-}" in
        24.04|26.04) ;;
        *) aviso "Versión no probada ($VERSION_ID). Recomendado: Kubuntu 24.04 o 26.04 LTS."
           preguntar "¿Seguir de todas formas?" n || exit 1 ;;
    esac

    # 3) ¿Es escritorio KDE Plasma? (solo aviso, no bloquea)
    if [[ "${XDG_CURRENT_DESKTOP:-}" != *KDE* ]]; then
        aviso "No parece que estés en KDE Plasma (escritorio: ${XDG_CURRENT_DESKTOP:-ninguno}). Se puede seguir."
    fi

    # 4) Conexión a Internet
    if ! curl -fsS --max-time 10 -o /dev/null https://ubuntu.com 2>/dev/null && ! curl -fsS --max-time 10 -o /dev/null https://github.com 2>/dev/null; then
        error "No hay conexión a Internet (no se puede abrir ubuntu.com ni github.com)."
        [[ "$MODO_SIMULAR" == "1" ]] || exit 1
    else
        ok "Conexión a Internet"
    fi

    # 5) Espacio libre (las herramientas de IA ocupan bastante)
    local libre_gb
    libre_gb=$(df -BG --output=avail "$HOME" | tail -1 | tr -dc '0-9')
    if [[ "${SO_CUSTOM_ISO:-0}" == "1" ]]; then
        ok "Construyendo la ISO de Aurora: no se mira el espacio libre"
    elif (( libre_gb < 40 )); then
        aviso "Solo quedan ${libre_gb} GB libres. Se recomiendan al menos 40 GB (PyTorch + CUDA + modelos de IA)."
        preguntar "¿Seguir de todas formas?" n || exit 1
    else
        ok "Espacio libre: ${libre_gb} GB"
    fi

    # 6) Pedir la contraseña de sudo una sola vez al principio
    if [[ "$MODO_SIMULAR" == "0" ]]; then
        info "Te pediré tu contraseña para poder instalar programas:"
        sudo -v
        # Mantener sudo "despierto" mientras dure el script
        while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done 2>/dev/null &
    else
        aviso "MODO SIMULACIÓN: no se va a instalar ni cambiar nada, solo se enseña."
    fi
}

# --- Ejecutar los módulos ----------------------------------------------------------
MODULOS_FALLIDOS=()
ejecutar_modulos() {
    local m nombre ejecutados=0
    for m in "$RAIZ"/modulos/[0-9][0-9]-*.sh; do
        nombre="$(basename "$m" .sh)"; nombre="${nombre#*-}"

        # Si se usó --solo, saltar los módulos que no estén en la lista
        if [[ -n "$SOLO" && ",$SOLO," != *",$nombre,"* ]]; then
            continue
        fi

        # Cada módulo define una función "modulo_<nombre>" que hace el trabajo.
        # Se ejecuta aparte: si uno falla (p. ej. el de NVIDIA en una máquina virtual),
        # se avisa y se sigue con los demás en vez de pararlo todo.
        set +e
        trap - ERR
        (
            set -e
            trap "$AVISO_FALLO" ERR
            # shellcheck source=/dev/null
            source "$m"
            "modulo_${nombre}"
        )
        local rc=$?
        set -e
        trap "$AVISO_FALLO" ERR
        if (( rc != 0 )); then
            MODULOS_FALLIDOS+=("$nombre")
            error "El módulo «$nombre» no ha terminado bien. Sigo con los demás."
        fi
        ejecutados=$((ejecutados + 1))
    done

    if (( ejecutados == 0 )); then
        error "Ningún módulo coincide con '--solo $SOLO'. Usa --lista para ver los nombres."
        exit 1
    fi
}

resumen_final() {
    titulo "¡Terminado!"
    ok "Registro completo guardado en: $REGISTRO"
    if (( ${#MODULOS_FALLIDOS[@]} > 0 )); then
        error "Módulos con fallos: ${MODULOS_FALLIDOS[*]}. Para repetir solo esos: ./instalar.sh --solo $(IFS=,; echo "${MODULOS_FALLIDOS[*]}")"
        info "El motivo está en el registro: $REGISTRO"
    fi
    if [[ -f "$REINICIO_ARCHIVO" ]]; then REINICIO_NECESARIO=1; rm -f "$REINICIO_ARCHIVO"; fi
    if [[ "$REINICIO_NECESARIO" == "1" ]]; then
        aviso "Reinicia el PC para que todos los cambios se apliquen (driver de NVIDIA, grupo docker...)."
        if [[ "$MODO_SIMULAR" == "0" ]] && preguntar "¿Reiniciar ahora?" n; then
            sudo reboot
        fi
    fi
    info "Después de reiniciar, ejecuta  ./comprobar.sh  para ver que todo funciona."
}

comprobaciones_iniciales
ejecutar_modulos
resumen_final
