#!/usr/bin/env bash
# DESCRIPCIÓN: Driver propietario de NVIDIA y CUDA (para la RTX 4060)
# =============================================================================
#  Módulo 10 — NVIDIA
#  - Instala el driver propietario recomendado por Ubuntu para tu tarjeta
#    (con "ubuntu-drivers", la herramienta oficial; evita los líos de instalar
#    drivers a mano desde la web de NVIDIA).
#  - Opcionalmente instala el "CUDA Toolkit" (para compilar programas CUDA).
#    OJO: PyTorch y Ollama ya traen su propia parte de CUDA, así que el
#    toolkit NO es imprescindible para usar IA. Por eso se pregunta.
#  - Si no hay tarjeta NVIDIA (por ejemplo, en una máquina virtual),
#    el módulo se salta solo.
# =============================================================================

modulo_nvidia() {
    titulo "Tarjeta gráfica NVIDIA"

    if ! hay_gpu_nvidia; then
        saltado "No se ha detectado ninguna tarjeta NVIDIA (normal en una máquina virtual). Se salta este módulo."
        return 0
    fi
    ok "Tarjeta detectada: $(lspci | grep -iE 'vga|3d' | grep -i nvidia | sed 's/.*: //' | head -1)"

    # --- Driver ---
    if existe_comando nvidia-smi && nvidia-smi >/dev/null 2>&1; then
        ok "El driver de NVIDIA ya está funcionando ($(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1))"
    elif dpkg -l 'nvidia-driver-*' 2>/dev/null | grep -q '^ii'; then
        ok "El driver de NVIDIA ya está instalado (falta reiniciar para que funcione)"
        pedir_reinicio
    else
        instalar_apt ubuntu-drivers-common
        info "Driver recomendado para tu tarjeta:"
        ubuntu-drivers devices 2>/dev/null | grep -i recommended | sed 's/^/      /' || true
        if preguntar "¿Instalar el driver propietario de NVIDIA recomendado? (cambio grande, necesita reiniciar)" s; then
            ejecutar sudo ubuntu-drivers install
            pedir_reinicio
        else
            saltado "Driver de NVIDIA"
        fi
    fi

    # --- CUDA Toolkit (opcional) ---
    if existe_comando nvcc; then
        ok "CUDA Toolkit ya instalado ($(nvcc --version | grep -o 'release [0-9.]*'))"
    elif preguntar "¿Instalar también el CUDA Toolkit? (unos 4 GB; solo hace falta para compilar programas CUDA, no para usar PyTorch u Ollama)" n; then
        instalar_apt nvidia-cuda-toolkit
    else
        saltado "CUDA Toolkit (PyTorch y Ollama funcionan sin él)"
    fi
}
