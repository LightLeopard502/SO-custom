import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "sonido"
    function lista(xs) { var o = []; for (var i = 0; i < (xs || []).length; i++) o.push({ clave: xs[i].id, texto: xs[i].nombre }); return o }
    function activa(xs) { for (var i = 0; i < (xs || []).length; i++) if (xs[i].activa) return xs[i].id; return "" }
    Grupo {
        titulo: "Salida"
        Fila {
            titulo: "Volumen"
            Desliza { width: 340; iconoIzq: "altavoz"; iconoDer: "sonido"; valor: p.d.volumen || 0
                onMover: (v) => aj.hacer("volumen", [v]); onSoltar: (v) => aj.hacer("volumen", [v]) }
        }
        Fila {
            titulo: "Silenciar"
            Interruptor { activo: !!p.d.mudo; onCambiar: aj.hacer("mudo", []) }
        }
        Fila {
            titulo: "Por dónde suena"
            Selector { actual: p.activa(p.d.salidas); opciones: p.lista(p.d.salidas); onElegir: (c) => aj.hacer("salida", [c]) }
        }
    }
    Grupo {
        titulo: "Entrada"
        Fila {
            titulo: "Micrófono"
            Selector { actual: p.activa(p.d.entradas); opciones: p.lista(p.d.entradas); onElegir: (c) => aj.hacer("entrada", [c]) }
        }
        Fila {
            titulo: "Volumen del micrófono"
            Desliza { width: 340; iconoIzq: "micro"; valor: p.d.micro || 0
                onMover: (v) => aj.hacer("micro", [v]); onSoltar: (v) => aj.hacer("micro", [v]) }
        }
        Fila {
            titulo: "Silenciar el micrófono"
            Interruptor { activo: !!p.d.microMudo; onCambiar: aj.hacer("micro-mudo", []) }
        }
    }
    Grupo {
        titulo: "Opciones"
        Fila { titulo: "Avanzado"; subtitulo: "Perfiles de la tarjeta de sonido y volumen por aplicación"; pulsable: true; flecha: true
            onPulsado: aj.hacer("kcm", ["kcm_pulseaudio"]) }
    }
}
