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
#  - Generador de imágenes (opcional, solo con gráfica NVIDIA): ComfyUI + Z-Image Turbo
#    (fotos realistas, licencia Apache 2.0) en ~/ia/comfyui. Unos 12 GB de modelos.
#    Lo usan la app «Imágenes», Auraxia y la orden  aurora-imagen crear "..."
#    Solo se enciende al pedir una imagen y se apaga solo tras 10 minutos sin usarlo.
#  - Vídeos cortos (opcional, con lo anterior): Wan 2.2 de 5B. Unos 13 GB más de modelos.
# =============================================================================

DIR_IA="${DIR_IA:-$HOME/ia}"
DIR_COMFYUI="$DIR_IA/comfyui"
# Archivos del modelo de imágenes (versión int8: cabe en 8 GB y casi no pierde calidad)
URL_ZIMAGE="https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files"
MODELOS_IMAGEN=(
    "diffusion_models|z_image_turbo_int8_convrot.safetensors|diffusion_models/z_image_turbo_int8_convrot.safetensors|be517ebd47c912a5626a588e1aeea43e6be4a43c0cdcd2b48a2a780d9f358635"
    "text_encoders|qwen_3_4b_fp8_mixed.safetensors|text_encoders/qwen_3_4b_fp8_mixed.safetensors|"
    "vae|ae.safetensors|vae/ae.safetensors|"
)
# Vídeos cortos (opcional): Wan 2.2 de 5B, licencia Apache 2.0. La versión fp8 cabe en 8 GB de gráfica
URL_HF="https://huggingface.co"
MODELOS_VIDEO=(
    "diffusion_models|Wan2_2-TI2V-5B_fp8_e4m3fn_scaled_KJ.safetensors|Kijai/WanVideo_comfy_fp8_scaled/resolve/main/TI2V|"
    "text_encoders|umt5_xxl_fp8_e4m3fn_scaled.safetensors|Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/text_encoders|"
    "vae|wan2.2_vae.safetensors|Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/vae|"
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

_ia_imagenes() {
    titulo "Generador de imágenes en local (ComfyUI + Z-Image Turbo)"
    if ! hay_gpu_nvidia && [[ "$MODO_SIMULAR" == "0" ]]; then
        saltado "Generador de imágenes (necesita una gráfica NVIDIA; en una máquina virtual no va)"
        return 0
    fi
    local py="$DIR_COMFYUI/venv/bin/python"
    if [[ -f "$DIR_COMFYUI/main.py" && -x "$py" ]]; then
        ok "ComfyUI ya instalado en $DIR_COMFYUI"
        if [[ "$MODO_SIMULAR" == "0" ]] && [[ -d "$DIR_COMFYUI/.git" ]]; then
            info "Actualizando ComfyUI..."
            git -C "$DIR_COMFYUI" pull --ff-only -q 2>/dev/null \
                && "$py" -m pip install --quiet -r "$DIR_COMFYUI/requirements.txt" \
                || aviso "No se pudo actualizar ComfyUI (se sigue con la versión que tienes)."
        fi
    elif preguntar "¿Instalar el generador de imágenes realistas en tu PC? (ComfyUI + Z-Image Turbo, unos 15 GB en total)" s; then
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

    # Modelos (unos 12 GB). Se pueden reanudar si se corta internet.
    local m carpeta nombre ruta sha fallo=0
    for m in "${MODELOS_IMAGEN[@]}"; do
        IFS='|' read -r carpeta nombre ruta sha <<<"$m"
        _ia_bajar "$URL_ZIMAGE/$ruta" "$DIR_COMFYUI/models/$carpeta/$nombre" "$sha" || fallo=1
    done
    (( fallo )) && aviso "Faltan modelos por bajar: el generador no funcionará hasta que estén."

    # Vídeos: si ya se empezaron a bajar, se terminan sin volver a preguntar
    local dif="$DIR_COMFYUI/models/diffusion_models/${MODELOS_VIDEO[0]#*|}"; dif="${dif%%|*}"
    if [[ -f "$dif" ]] || preguntar "¿Añadir también vídeos cortos (Wan 2.2)? (unos 13 GB más; cada vídeo tarda varios minutos)" s; then
        fallo=0
        for m in "${MODELOS_VIDEO[@]}"; do
            IFS='|' read -r carpeta nombre ruta sha <<<"$m"
            _ia_bajar "$URL_HF/$ruta/$nombre" "$DIR_COMFYUI/models/$carpeta/$nombre" "$sha" || fallo=1
        done
        (( fallo )) && aviso "Faltan modelos de vídeo por bajar: las imágenes funcionan, los vídeos todavía no."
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
