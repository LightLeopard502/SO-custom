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
#  - Modelo recomendado para 8 GB de VRAM: uno de ~8 mil millones de
#    parámetros (unos 5 GB). Se pregunta antes de descargarlo.
# =============================================================================

DIR_IA="${DIR_IA:-$HOME/ia}"
VENV_PYTORCH="$DIR_IA/pytorch"
# Modelo que se ofrece descargar. Se puede cambiar así:
#   MODELO_OLLAMA=llama3.1:8b ./instalar.sh --solo ia
MODELO_OLLAMA="${MODELO_OLLAMA:-qwen3:8b}"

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
        elif preguntar "¿Descargar ahora el modelo $MODELO_OLLAMA (~5 GB, va bien con 8 GB de VRAM)?" n; then
            ejecutar ollama pull "$MODELO_OLLAMA"
        else
            saltado "Descarga de modelo (luego puedes hacer: ollama pull $MODELO_OLLAMA)"
        fi
    fi

    # --- PyTorch ---
    if [[ -x "$VENV_PYTORCH/bin/python" ]] && "$VENV_PYTORCH/bin/python" -c "import torch" 2>/dev/null; then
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
}
