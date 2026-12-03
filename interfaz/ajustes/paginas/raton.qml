import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "raton"
    Grupo {
        titulo: "Ratón"
        Fila {
            titulo: "Modo zurdo"
            subtitulo: "Cambia el botón izquierdo por el derecho"
            Interruptor { activo: !!p.d.zurdo; onCambiar: (v) => aj.hacer("raton-zurdo", [v]) }
        }
        Fila { titulo: "Velocidad, aceleración y botones"; pulsable: true; flecha: true
            onPulsado: aj.hacer("kcm", ["kcm_mouse"]) }
    }
    Grupo {
        titulo: "Panel táctil"
        Fila { titulo: "Gestos, toque para hacer clic y desplazamiento"; subtitulo: "Solo en portátiles"; pulsable: true; flecha: true
            onPulsado: aj.hacer("kcm", ["kcm_touchpad"]) }
    }
}
