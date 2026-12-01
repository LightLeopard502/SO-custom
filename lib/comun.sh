#!/usr/bin/env bash
# shellcheck disable=SC2034  # REINICIO_NECESARIO y colores se usan desde instalar.sh
# =============================================================================
#  lib/comun.sh — Funciones de ayuda que usan todos los módulos
# =============================================================================
#  Este archivo no se ejecuta solo: lo "carga" instalar.sh al principio.
#  Aquí están las piezas repetidas (mensajes de colores, preguntas sí/no,
#  instalar paquetes sin repetir trabajo, modo simulación...), para que
#  cada módulo sea corto y fácil de leer.
# =============================================================================

# --- Colores para los mensajes (solo si la salida es una terminal) -----------
if [[ -t 1 ]]; then
    C_AZUL=$'\e[1;34m'; C_VERDE=$'\e[1;32m'; C_AMARILLO=$'\e[1;33m'
    C_ROJO=$'\e[1;31m'; C_GRIS=$'\e[2m'; C_FIN=$'\e[0m'
else
    C_AZUL=""; C_VERDE=""; C_AMARILLO=""; C_ROJO=""; C_GRIS=""; C_FIN=""
fi

# --- Mensajes -----------------------------------------------------------------
# Todo lo que se muestra también se guarda en el archivo de registro ($REGISTRO).
_registrar() { [[ -n "${REGISTRO:-}" ]] && printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$REGISTRO"; return 0; }

titulo()  { printf '\n%s==> %s%s\n' "$C_AZUL" "$*" "$C_FIN"; _registrar "== $*"; }
info()    { printf '    %s\n' "$*"; _registrar "   $*"; }
ok()      { printf '    %s✔ %s%s\n' "$C_VERDE" "$*" "$C_FIN"; _registrar "OK $*"; }
aviso()   { printf '    %s⚠ %s%s\n' "$C_AMARILLO" "$*" "$C_FIN"; _registrar "AVISO $*"; }
error()   { printf '    %s✖ %s%s\n' "$C_ROJO" "$*" "$C_FIN" >&2; _registrar "ERROR $*"; }
saltado() { printf '    %s↷ %s%s\n' "$C_GRIS" "$*" "$C_FIN"; _registrar "SALTADO $*"; }

# --- Preguntar sí/no ----------------------------------------------------------
# Uso:  if preguntar "¿Instalar X?" s; then ...; fi
#   El segundo parámetro es la respuesta por defecto (s = sí, n = no)
#   y es la que se usa si el usuario solo pulsa Intro.
#   Con la opción --si, se responde "sí" a todo automáticamente,
#   EXCEPTO a las preguntas marcadas como opcionales con "n" por defecto,
#   que siguen respondiéndose "no" (por ejemplo, descargar modelos de 5 GB).
preguntar() {
    local pregunta="$1" defecto="${2:-s}" respuesta opciones
    if [[ "$defecto" == "s" ]]; then opciones="[S/n]"; else opciones="[s/N]"; fi

    if [[ "${MODO_SI:-0}" == "1" ]]; then
        info "$pregunta $opciones -> automático: $defecto"
        [[ "$defecto" == "s" ]]
        return
    fi

    while true; do
        read -r -p "    ${C_AMARILLO}?${C_FIN} $pregunta $opciones " respuesta </dev/tty || respuesta=""
        respuesta="${respuesta:-$defecto}"
        case "${respuesta,,}" in
            s|si|sí|y|yes) _registrar "PREGUNTA $pregunta -> sí"; return 0 ;;
            n|no)          _registrar "PREGUNTA $pregunta -> no"; return 1 ;;
            *) echo "    Responde s (sí) o n (no)." ;;
        esac
    done
}

# --- Ejecutar comandos (respeta el modo simulación) ---------------------------
# En modo --simular solo se ENSEÑA el comando, no se ejecuta nada.
ejecutar() {
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        printf '    %s[simulación]%s %s\n' "$C_GRIS" "$C_FIN" "$*"
        _registrar "SIMULACIÓN $*"
        return 0
    fi
    _registrar "EJECUTA $*"
    "$@"
}

# --- Comprobaciones rápidas ---------------------------------------------------
existe_comando()      { command -v "$1" >/dev/null 2>&1; }
paquete_instalado()   { dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q "install ok installed"; }
flatpak_instalado()   { existe_comando flatpak && flatpak info "$1" >/dev/null 2>&1; }
hay_gpu_nvidia()      { lspci 2>/dev/null | grep -qiE 'vga|3d|display' && lspci 2>/dev/null | grep -iE 'vga|3d|display' | grep -qi nvidia; }

# --- Instalar paquetes apt SOLO si faltan (esto hace el script idempotente) ---
# Uso:  instalar_apt git curl htop
instalar_apt() {
    local faltan=() p
    for p in "$@"; do
        if paquete_instalado "$p"; then
            ok "$p ya estaba instalado"
        else
            faltan+=("$p")
        fi
    done
    [[ ${#faltan[@]} -eq 0 ]] && return 0

    info "Instalando: ${faltan[*]}"
    _apt_actualizar_si_hace_falta
    if ejecutar sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "${faltan[@]}"; then
        return 0
    fi

    # Si un solo paquete no existe en esta versión de Kubuntu, apt no instala ninguno.
    # Probamos uno a uno para que lo demás sí se instale, y avisamos de lo que falte.
    aviso "No se pudieron instalar todos juntos. Probando uno a uno..."
    local fallan=()
    for p in "${faltan[@]}"; do
        ejecutar sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "$p" >/dev/null 2>&1 || fallan+=("$p")
    done
    if (( ${#fallan[@]} > 0 )); then
        aviso "No se han podido instalar: ${fallan[*]} (se sigue con lo demás)"
    fi
    return 0
}

# Hace "apt-get update" como mucho una vez por ejecución
# (o de nuevo si un módulo ha añadido un repositorio nuevo).
_APT_ACTUALIZADO=0
_apt_actualizar_si_hace_falta() {
    if [[ "$_APT_ACTUALIZADO" == "0" ]]; then
        ejecutar sudo apt-get update
        _APT_ACTUALIZADO=1
    fi
}
apt_marcar_cambios() { _APT_ACTUALIZADO=0; }

# --- Instalar apps Flatpak (desde Flathub) solo si faltan ---------------------
# Uso:  instalar_flatpak com.usebottles.bottles "Bottles"
instalar_flatpak() {
    local id="$1" nombre="${2:-$1}"
    if flatpak_instalado "$id"; then
        ok "$nombre ya estaba instalado (Flatpak)"
        return 0
    fi
    asegurar_flathub
    info "Instalando $nombre desde Flathub..."
    local intento
    for intento in 1 2 3; do
        if ejecutar sudo flatpak install -y --noninteractive flathub "$id"; then
            return 0
        fi
        [[ "${SO_CUSTOM_ISO:-0}" == "1" && $intento -lt 3 ]] || break
        aviso "No se pudo instalar $nombre (intento $intento de 3). Reintentando..."
        sleep 20
    done
    # Al construir la ISO, algunas apps (las que descargan parte de su contenido al
    # instalarse, como Spotify) pueden no instalarse dentro de la «jaula»: se dejan
    # apuntadas y el sistema las instala solo en el primer arranque con Internet.
    if [[ "${SO_CUSTOM_ISO:-0}" == "1" ]]; then
        aviso "$nombre se instalará en el primer arranque con Internet"
        echo "$id" | sudo tee -a /var/lib/aurora-flatpak-pendientes >/dev/null
        return 0
    fi
    return 1
}

# Instala Flatpak y añade la tienda Flathub si todavía no están.
# La usan varios módulos (apps, windows), por eso vive aquí.
asegurar_flathub() {
    instalar_apt flatpak plasma-discover-backend-flatpak
    if existe_comando flatpak && flatpak remotes --columns=name 2>/dev/null | grep -qx flathub; then
        return 0
    fi
    info "Añadiendo la tienda Flathub..."
    ejecutar sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
}

# --- Añadir un repositorio apt con su llave, sin duplicarlo --------------------
# Uso:  anadir_repo_apt <nombre> <url_llave> "<línea deb sin signed-by>"
#   Crea /etc/apt/keyrings/<nombre>.gpg y /etc/apt/sources.list.d/<nombre>.list
#   Si ya existen, no hace nada.
anadir_repo_apt() {
    local nombre="$1" url_llave="$2" linea="$3"
    local llave="/etc/apt/keyrings/${nombre}.gpg"
    local lista="/etc/apt/sources.list.d/${nombre}.list"

    if [[ -f "$llave" && -f "$lista" ]]; then
        ok "Repositorio '$nombre' ya estaba configurado"
        return 0
    fi
    info "Añadiendo repositorio oficial '$nombre'..."
    ejecutar sudo install -d -m 0755 /etc/apt/keyrings
    if [[ "${MODO_SIMULAR:-0}" == "1" ]]; then
        ejecutar "curl -fsSL $url_llave | gpg --dearmor > $llave"
        ejecutar "echo 'deb [signed-by=$llave] $linea' > $lista"
    else
        # Primero se descarga a un archivo temporal: si la descarga falla,
        # no se deja una llave vacía o a medias en el sistema.
        local temporal; temporal="$(mktemp)"
        if ! curl -fsSL "$url_llave" -o "$temporal"; then
            rm -f "$temporal"
            error "No se pudo descargar la llave del repositorio '$nombre' ($url_llave)."
            error "Revisa tu conexión y vuelve a ejecutar el script; lo ya instalado se saltará."
            return 1
        fi
        gpg --dearmor <"$temporal" | sudo tee "$llave" >/dev/null
        rm -f "$temporal"
        sudo chmod a+r "$llave"
        echo "deb [arch=$(dpkg --print-architecture) signed-by=$llave] $linea" | sudo tee "$lista" >/dev/null
    fi
    apt_marcar_cambios
}

# --- Avisar de que hará falta reiniciar al final --------------------------------
REINICIO_NECESARIO=0
pedir_reinicio() {
    REINICIO_NECESARIO=1
    # Los módulos se ejecutan aparte: dejamos una marca en un archivo para el resumen final
    if [[ -n "${REINICIO_ARCHIVO:-}" ]]; then : > "$REINICIO_ARCHIVO"; fi
    aviso "Este cambio necesita reiniciar el PC (te lo recordaré al final)."; }
