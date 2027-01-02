#!/usr/bin/env bash
# DESCRIPCIÓN: IA local: Ollama (modelos de lenguaje) y PyTorch con CUDA
# =============================================================================
#  Módulo 40 — Inteligencia artificial en local
#  - Ollama: ejecuta modelos de IA (tipo ChatGPT) en tu propio PC, usando la
#    RTX 4060. Se instala con el instalador oficial y queda como servicio.
#  - PyTorch: la librería de IA más usada en Python. Se instala dentro de un
#    "entorno virtual" (una carpeta aislada) para no mezclarse con el sistema:
#        ~/ia/pytorch
#    Para usarlo:   source ~/ia/pytorch/bin/activate
#  - Modelo de Auraxia: Qwen 3.5 de 9 mil millones de parámetros (6,6 GB). Cabe entero
#    en los 8 GB de la RTX 4060, entiende imágenes (la captura inteligente) y sabe usar
#    herramientas (el control del PC). Gratis y sin internet. En una máquina virtual se
#    baja el de 4B, que va bien sin gráfica.
#  - Generador de imágenes (opcional, solo con gráfica NVIDIA): ComfyUI + Flux.1 Dev
#    comprimido (GGUF) en ~/ia/comfyui. Unos 10 GB de modelos.
#    Lo usan la app «Imágenes», Auraxia y la orden  aurora-imagen crear "..."
#    Solo se enciende al pedir una imagen y se apaga solo tras 10 minutos sin usarlo.
#  - Vídeos cortos (opcional, con lo anterior): Wan 2.2 de 14B en dos fases, con los
#    aceleradores LightX2V de 4 pasos. Unos 24 GB más de modelos.
#  - Los modelos de antes (Z-Image Turbo y Wan 2.2 de 5B) se borran solos al actualizar.
# =============================================================================

DIR_IA="${DIR_IA:-$HOME/ia}"
DIR_COMFYUI="$DIR_IA/comfyui"
URL_HF="https://huggingface.co"
# Cada modelo: carpeta dentro de ComfyUI/models | archivo | de dónde se baja | sha256 (si se conoce)
# Los nombres tienen que coincidir con los de interfaz/imagenes/generador.py
MODELOS_IMAGEN=(
    "unet|flux1-dev-Q4_K_S.gguf|city96/FLUX.1-dev-gguf/resolve/main|"
    "clip|t5-v1_1-xxl-encoder-Q4_K_S.gguf|city96/t5-v1_1-xxl-encoder-gguf/resolve/main|"
    "clip|clip_l.safetensors|comfyanonymous/flux_text_encoders/resolve/main|"
    # el VAE de Flux. En black-forest-labs hay que iniciar sesión para bajarlo; este es el mismo archivo, sin cuenta
    "vae|ae.safetensors|Comfy-Org/z_image_turbo/resolve/main/split_files/vae|afc8e28272cd15db3919bacdb6918ce9c1ed22e96cb12c4d5ed0fba823529e38"
)
MODELOS_VIDEO=(
    "unet|Wan2.2-I2V-A14B-HighNoise-Q3_K_M.gguf|QuantStack/Wan2.2-I2V-A14B-GGUF/resolve/main/HighNoise|"
    "unet|Wan2.2-I2V-A14B-LowNoise-Q3_K_M.gguf|QuantStack/Wan2.2-I2V-A14B-GGUF/resolve/main/LowNoise|"
    "clip|umt5_xxl_fp8_e4m3fn_scaled.safetensors|Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/text_encoders|"
    "vae|wan_2.1_vae.safetensors|Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/vae|"
    "loras|wan2.2_i2v_lightx2v_4steps_lora_v1_high_noise.safetensors|Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/loras|"
    "loras|wan2.2_i2v_lightx2v_4steps_lora_v1_low_noise.safetensors|Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/loras|"
)
# Los de antes (Z-Image Turbo y Wan 2.2 de 5B): ya no se usan y se borran para no ocupar sitio
MODELOS_VIEJOS=(
    "diffusion_models/z_image_turbo_int8_convrot.safetensors"
    "text_encoders/qwen_3_4b_fp8_mixed.safetensors"
    "diffusion_models/Wan2_2-TI2V-5B_fp8_e4m3fn_scaled_KJ.safetensors"
    "vae/wan2.2_vae.safetensors"
)
VENV_PYTORCH="$DIR_IA/pytorch"
# Modelo que se ofrece descargar. Se puede cambiar así:
#   MODELO_OLLAMA=llama3.1:8b ./instalar.sh --solo ia
if [[ -z "${MODELO_OLLAMA:-}" ]]; then
    if systemd-detect-virt --vm --quiet 2>/dev/null; then MODELO_OLLAMA="qwen3.5:4b"; else MODELO_OLLAMA="qwen3.5:9b"; fi
fi

modulo_ia() {
    titulo "IA local (Ollama + PyTorch)"

    # --- Ollama ---
    if existe_comando ollama; then
        ok "Ollama ya instalado ($(ollama --version 2>/dev/null | grep -o '[0-9][0-9.]*' | head -1))"
    elif preguntar "¿Instalar Ollama (IA local) con su instalador oficial?" s; then
        ejecutar sh -c "curl -fsSL https://ollama.com/install.sh | sh"
    else
        saltado "Ollama"
    fi

    # Descargar un modelo (opcional, ocupa varios GB)
    if existe_comando ollama || [[ "$MODO_SIMULAR" == "1" ]]; then
        if [[ "$MODO_SIMULAR" == "0" ]] && ollama list 2>/dev/null | awk '{print $1}' | grep -qx "$MODELO_OLLAMA"; then
            ok "Modelo $MODELO_OLLAMA ya descargado"
        elif preguntar "¿Descargar ahora el modelo de Auraxia $MODELO_OLLAMA ($( [[ "$MODELO_OLLAMA" == *:4b ]] && echo "unos 3-4 GB" || echo "unos 6,6 GB" ); lo usan Auraxia, la captura y el control del PC)?" s; then
            ejecutar ollama pull "$MODELO_OLLAMA"
        else
            saltado "Descarga de modelo (luego puedes hacer: ollama pull $MODELO_OLLAMA)"
        fi
    fi

    # --- PyTorch ---
    if ! hay_gpu_nvidia && [[ "$MODO_SIMULAR" == "0" ]]; then
        saltado "PyTorch con CUDA (no hay gráfica NVIDIA; p. ej. en una máquina virtual)"
    elif [[ -x "$VENV_PYTORCH/bin/python" ]] && "$VENV_PYTORCH/bin/python" -c "import torch" 2>/dev/null; then
        ok "PyTorch ya instalado en $VENV_PYTORCH ($("$VENV_PYTORCH/bin/python" -c 'import torch; print(torch.__version__)'))"
    elif preguntar "¿Instalar PyTorch con soporte CUDA en $VENV_PYTORCH? (descarga ~3 GB)" s; then
        instalar_apt python3-venv python3-pip
        ejecutar mkdir -p "$DIR_IA"
        if [[ ! -x "$VENV_PYTORCH/bin/python" ]]; then
            ejecutar python3 -m venv "$VENV_PYTORCH"
        fi
        ejecutar "$VENV_PYTORCH/bin/pip" install --upgrade pip
        # Los paquetes de PyTorch para Linux ya incluyen CUDA dentro.
        ejecutar "$VENV_PYTORCH/bin/pip" install torch torchvision torchaudio
    else
        saltado "PyTorch"
    fi

    # --- Generador de imágenes ---
    _ia_imagenes
}

# Descarga un archivo grande con reanudación (si se corta, sigue donde iba)
_ia_bajar() {
    local url="$1" destino="$2" sha="${3:-}"
    if [[ -s "$destino" && ! -f "$destino.parcial" ]]; then
        ok "Ya descargado: $(basename "$destino")"
        return 0
    fi
    ejecutar mkdir -p "$(dirname "$destino")"
    info "Descargando $(basename "$destino")..."
    if [[ "$MODO_SIMULAR" == "1" ]]; then
        ejecutar curl -fL -C - --retry 5 -o "$destino" "$url"
        return 0
    fi
    touch "$destino.parcial"
    if ! curl -fL -C - --retry 5 --retry-delay 3 --progress-bar -o "$destino" "$url"; then
        error "No se pudo descargar $(basename "$destino"). Vuelve a ejecutar el instalador: seguirá donde iba."
        return 1
    fi
    if [[ -n "$sha" ]] && ! echo "$sha  $destino" | sha256sum -c --quiet - 2>/dev/null; then
        error "$(basename "$destino") ha llegado dañado. Se borra para bajarlo otra vez la próxima vez."
        rm -f "$destino" "$destino.parcial"
        return 1
    fi
    rm -f "$destino.parcial"
    ok "$(basename "$destino") listo"
}

# Baja una lista de modelos. Falla si falta alguno, pero intenta todos.
_ia_bajar_modelos() {
    local m carpeta nombre ruta sha fallo=0
    for m in "$@"; do
        IFS='|' read -r carpeta nombre ruta sha <<<"$m"
        _ia_bajar "$URL_HF/$ruta/$nombre" "$DIR_COMFYUI/models/$carpeta/$nombre" "$sha" || fallo=1
    done
    return "$fallo"
}

# Borra los modelos que ya no se usan y aprovecha los que sí (para no volver a bajarlos)
_ia_quitar_modelos_viejos() {
    local modelos="$DIR_COMFYUI/models" v gb
    # el que entiende el texto de los vídeos es el mismo que antes: solo cambia de carpeta
    local umt5="umt5_xxl_fp8_e4m3fn_scaled.safetensors"
    if [[ -f "$modelos/text_encoders/$umt5" && ! -e "$modelos/clip/$umt5" ]]; then
        ejecutar mkdir -p "$modelos/clip"
        [[ -f "$modelos/text_encoders/$umt5.parcial" ]] && ejecutar mv "$modelos/text_encoders/$umt5.parcial" "$modelos/clip/"
        ejecutar mv "$modelos/text_encoders/$umt5" "$modelos/clip/"
    fi
    for v in "${MODELOS_VIEJOS[@]}"; do
        [[ -f "$modelos/$v" || -f "$modelos/$v.parcial" ]] || continue
        gb="$(du -h "$modelos/$v" 2>/dev/null | cut -f1 || true)"
        ejecutar rm -f "$modelos/$v" "$modelos/$v.parcial"
        ok "Borrado el modelo antiguo $(basename "$v") (${gb:-0} liberados)"
    done
}

# ¿Cabe lo que falta por bajar? Uso: _ia_cabe GB_QUE_OCUPAN_TODOS "${MODELOS[@]}"
_ia_cabe() {
    local gb="$1" m carpeta nombre resto tengo=0 libre; shift
    for m in "$@"; do
        IFS='|' read -r carpeta nombre resto <<<"$m"
        tengo=$(( tengo + $(stat -c %s "$DIR_COMFYUI/models/$carpeta/$nombre" 2>/dev/null || echo 0) / 1000000000 ))
    done
    libre=$(( $(df -B1 --output=avail "$DIR_COMFYUI" 2>/dev/null | tail -1 || echo 0) / 1000000000 ))
    [[ "$MODO_SIMULAR" == "1" ]] && return 0
    (( libre >= gb - tengo + 5 )) && return 0          # 5 GB de margen para que el sistema respire
    error "No hay sitio en el disco: hacen falta $(( gb - tengo + 5 )) GB libres y quedan $libre."
    return 1
}

# Piezas añadidas a ComfyUI: la que lee modelos GGUF y la de Aurora (vídeos en dos fases sin llenar la RAM)
_ia_piezas_comfyui() {
    local py="$DIR_COMFYUI/venv/bin/python" gguf="$DIR_COMFYUI/custom_nodes/ComfyUI-GGUF" aurora="$DIR_COMFYUI/custom_nodes/aurora"
    if [[ -d "$gguf/.git" ]]; then
        [[ "$MODO_SIMULAR" == "1" ]] || git -C "$gguf" pull --ff-only -q 2>/dev/null || aviso "No se pudo actualizar ComfyUI-GGUF (se sigue con la versión que tienes)."
    else
        ejecutar git clone --depth 1 https://github.com/city96/ComfyUI-GGUF "$gguf" || { error "No se pudo descargar ComfyUI-GGUF"; return 1; }
    fi
    ejecutar "$py" -m pip install --quiet -r "$gguf/requirements.txt" || { error "No se pudo instalar ComfyUI-GGUF"; return 1; }
    ejecutar install -d "$aurora"
    ejecutar install -m 0644 "$RAIZ/interfaz/imagenes/nodo-comfyui/__init__.py" "$aurora/__init__.py"
}

_ia_imagenes() {
    titulo "Generador de imágenes en local (ComfyUI + Flux.1 Dev)"
    if ! hay_gpu_nvidia && [[ "$MODO_SIMULAR" == "0" ]]; then
        saltado "Generador de imágenes (necesita una gráfica NVIDIA; en una máquina virtual no va)"
        return 0
    fi
    local py="$DIR_COMFYUI/venv/bin/python"
    # apagado mientras se cambia por dentro (se enciende solo al pedir una imagen)
    [[ "$MODO_SIMULAR" == "1" ]] || systemctl --user stop aurora-comfyui.service 2>/dev/null || true
    if [[ -f "$DIR_COMFYUI/main.py" && -x "$py" ]]; then
        ok "ComfyUI ya instalado en $DIR_COMFYUI"
        if [[ "$MODO_SIMULAR" == "0" ]] && [[ -d "$DIR_COMFYUI/.git" ]]; then
            info "Actualizando ComfyUI..."
            git -C "$DIR_COMFYUI" pull --ff-only -q 2>/dev/null \
                && "$py" -m pip install --quiet -r "$DIR_COMFYUI/requirements.txt" \
                || aviso "No se pudo actualizar ComfyUI (se sigue con la versión que tienes)."
        fi
    elif preguntar "¿Instalar el generador de imágenes realistas en tu PC? (ComfyUI + Flux.1 Dev, unos 15 GB en total)" s; then
        instalar_apt git python3-venv python3-pip curl
        ejecutar mkdir -p "$DIR_IA"
        if [[ ! -d "$DIR_COMFYUI/.git" ]]; then
            ejecutar git clone --depth 1 https://github.com/Comfy-Org/ComfyUI "$DIR_COMFYUI" || { error "No se pudo descargar ComfyUI"; return 0; }
        fi
        [[ -x "$py" ]] || ejecutar python3 -m venv "$DIR_COMFYUI/venv"
        ejecutar "$DIR_COMFYUI/venv/bin/pip" install --quiet --upgrade pip
        # ComfyUI pide PyTorch con CUDA 13 (cu130). Si el driver es antiguo y no llega a CUDA 13, se usa cu128.
        local cuda indice="cu130"
        cuda="$(nvidia-smi 2>/dev/null | grep -o 'CUDA Version: [0-9]*' | grep -o '[0-9]*$' || true)"
        if [[ -n "$cuda" && "$cuda" -lt 13 ]]; then
            indice="cu128"
            aviso "Tu driver de NVIDIA solo llega a CUDA $cuda: se usa PyTorch $indice (actualiza el driver cuando puedas)."
        fi
        info "Instalando PyTorch ($indice) para el generador (unos 3 GB)..."
        ejecutar "$DIR_COMFYUI/venv/bin/pip" install --quiet torch torchvision torchaudio \
            --index-url "https://download.pytorch.org/whl/$indice" || { error "No se pudo instalar PyTorch"; return 0; }
        ejecutar "$DIR_COMFYUI/venv/bin/pip" install --quiet -r "$DIR_COMFYUI/requirements.txt" \
            || { error "No se pudieron instalar las piezas de ComfyUI"; return 0; }
    else
        saltado "Generador de imágenes (luego: ./instalar.sh --solo ia)"
        return 0
    fi

    _ia_piezas_comfyui || { aviso "El generador no funcionará hasta que se instale. Vuelve a ejecutar: ./instalar.sh --solo ia"; return 0; }

    # ¿Ya tenías vídeos? (los de antes o los de ahora, aunque sea a medias): se ponen los nuevos sin volver a preguntar
    local videos=0 v
    for v in "${MODELOS_VIEJOS[2]}" "unet/Wan2.2-I2V-A14B-HighNoise-Q3_K_M.gguf"; do
        [[ -f "$DIR_COMFYUI/models/$v" ]] && videos=1
    done
    _ia_quitar_modelos_viejos

    # Modelos de imagen (unos 10 GB). Se pueden reanudar si se corta internet.
    if _ia_cabe 10 "${MODELOS_IMAGEN[@]}"; then
        _ia_bajar_modelos "${MODELOS_IMAGEN[@]}" \
            || aviso "Faltan modelos por bajar: el generador no funcionará hasta que estén."
    fi

    # Vídeos
    if (( videos )) || preguntar "¿Añadir también vídeos cortos (Wan 2.2 de 14B)? (unos 24 GB más; cada vídeo tarda varios minutos)" s; then
        if _ia_cabe 24 "${MODELOS_VIDEO[@]}"; then
            _ia_bajar_modelos "${MODELOS_VIDEO[@]}" \
                || aviso "Faltan modelos de vídeo por bajar: las imágenes funcionan, los vídeos todavía no."
        fi
    else
        saltado "Vídeos cortos (luego: ./instalar.sh --solo ia)"
    fi

    # Servicio (solo se enciende al pedir una imagen) y temporizador que lo apaga tras 10 min sin uso
    local origen="$RAIZ/interfaz/systemd"
    ejecutar install -d "$HOME/.config/systemd/user" "$HOME/.config/systemd/user/timers.target.wants" "$HOME/.cache/aurora/comfyui-salida"
    ejecutar install -m 0644 "$origen/aurora-comfyui.service" "$origen/aurora-comfyui-reposo.service" \
        "$origen/aurora-comfyui-reposo.timer" "$HOME/.config/systemd/user/"
    ejecutar ln -sf "$HOME/.config/systemd/user/aurora-comfyui-reposo.timer" \
        "$HOME/.config/systemd/user/timers.target.wants/aurora-comfyui-reposo.timer"
    if [[ "$MODO_SIMULAR" == "0" ]]; then
        systemctl --user daemon-reload 2>/dev/null || true
        systemctl --user start aurora-comfyui-reposo.timer 2>/dev/null || true
    fi
    ok "Generador de imágenes listo. Pruébalo con:  aurora-imagen crear \"un gato naranja durmiendo al sol\""
}
