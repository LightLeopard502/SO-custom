"""Piezas de Aurora para ComfyUI: Wan 2.2 de 14B en 8 GB de gráfica y 16 GB de RAM.

Los tres modelos de un vídeo (el que entiende el texto y las dos fases) suman unos 21 GB. Con las
piezas normales ComfyUI los conserva todos hasta el final y no caben. Estas cargan un modelo, lo
usan y lo sueltan del todo antes de que se cargue el siguiente.

El instalador (modulos/40-ia.sh) copia esta carpeta en ComfyUI/custom_nodes/aurora.
"""
import gc

import comfy.model_management as mm
import nodes


def _vaciar():
    """Suelta de la gráfica y de la RAM todo lo que ya no usa nadie."""
    gc.collect()
    mm.cleanup_models()
    mm.soft_empty_cache()


class AuroraTextoWan:
    """Lo que se pide y lo que se evita → lo que entiende el modelo de vídeo. Luego suelta el traductor."""
    RETURN_TYPES = ("CONDITIONING", "CONDITIONING")
    FUNCTION = "leer"
    CATEGORY = "aurora"

    @classmethod
    def INPUT_TYPES(cls):
        return {"required": {"codificador": ("STRING", {}), "texto": ("STRING", {"multiline": True}),
                             "evitar": ("STRING", {"multiline": True})}}

    def leer(self, codificador, texto, evitar):
        mm.unload_all_models()
        _vaciar()
        clip = nodes.CLIPLoader().load_clip(codificador, "wan")[0]
        try:
            return tuple(clip.encode_from_tokens_scheduled(clip.tokenize(t)) for t in (texto, evitar))
        finally:
            del clip
            _vaciar()


class AuroraFaseWan:
    """Una de las dos fases de Wan 2.2: «desde» el paso X «hasta» el Y con su propio modelo GGUF."""
    RETURN_TYPES = ("LATENT",)
    FUNCTION = "crear"
    CATEGORY = "aurora"

    @classmethod
    def INPUT_TYPES(cls):
        return {"required": {
            "positivo": ("CONDITIONING",), "negativo": ("CONDITIONING",), "latente": ("LATENT",),
            "modelo": ("STRING", {}), "lora": ("STRING", {}), "shift": ("FLOAT", {"default": 5.0}),
            "semilla": ("INT", {"default": 0, "min": 0, "max": 0xffffffffffffffff}),
            "pasos": ("INT", {"default": 4, "min": 1}), "cfg": ("FLOAT", {"default": 1.0}),
            "desde": ("INT", {"default": 0, "min": 0}), "hasta": ("INT", {"default": 2, "min": 1})}}

    def crear(self, positivo, negativo, latente, modelo, lora, shift, semilla, pasos, cfg, desde, hasta):
        if "UnetLoaderGGUF" not in nodes.NODE_CLASS_MAPPINGS:
            raise RuntimeError("Falta ComfyUI-GGUF: vuelve a pasar el instalador (--solo ia)")
        mm.unload_all_models()
        _vaciar()
        m = nodes.NODE_CLASS_MAPPINGS["UnetLoaderGGUF"]().load_unet(modelo)[0]
        try:
            if lora:
                m = nodes.LoraLoaderModelOnly().load_lora_model_only(m, lora, 1.0)[0]
            m = nodes.NODE_CLASS_MAPPINGS["ModelSamplingSD3"]().patch(m, shift)[0]
            # la primera fase pone el ruido y deja el que sobra; la segunda sigue donde lo dejó
            return nodes.common_ksampler(m, semilla, pasos, cfg, "euler", "simple", positivo, negativo, latente,
                                         disable_noise=desde > 0, start_step=desde, last_step=hasta,
                                         force_full_denoise=hasta >= pasos)
        finally:
            del m
            _vaciar()


NODE_CLASS_MAPPINGS = {"AuroraTextoWan": AuroraTextoWan, "AuroraFaseWan": AuroraFaseWan}
NODE_DISPLAY_NAME_MAPPINGS = {"AuroraTextoWan": "Aurora: texto de Wan", "AuroraFaseWan": "Aurora: fase de Wan"}
