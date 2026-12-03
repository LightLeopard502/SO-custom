import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "isla"
    Grupo {
        titulo: "Qué enseña la isla"
        nota: "Al cambiar algo, la isla se reinicia sola en un segundo."
        Repeater {
            model: p.d.opciones || []
            Fila {
                required property var modelData
                titulo: modelData.texto
                Interruptor { activo: modelData.activa; onCambiar: (v) => aj.hacer("isla", [modelData.clave, v]) }
            }
        }
    }
    Grupo {
        titulo: "Calendario"
        Fila {
            iconoCuadro: "hora"; colorCuadro: "#FF453A"
            titulo: "Google Calendar"
            subtitulo: p.d.calendario ? "Conectado: te avisa 5 minutos antes de cada evento" : "Avisos de tus reuniones con botón para unirte"
            Boton { texto: p.d.calendario ? "Cambiar…" : "Conectar…"; principal: !p.d.calendario; onPulsado: aj.hacer("isla-calendario", []) }
        }
    }
}
