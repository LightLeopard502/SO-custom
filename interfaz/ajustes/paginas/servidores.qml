import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "servidores"
    Grupo {
        titulo: "Tus servidores"
        nota: "Aurora comprueba cada pocos minutos que responden y te avisa en la isla si alguno se cae."
        Repeater {
            model: p.d.servidores || []
            Fila {
                required property var modelData
                iconoCuadro: "servidores"; colorCuadro: "#5B6CFF"
                titulo: modelData.nombre || ""
                subtitulo: modelData.detalle || modelData.url || ""
                Estado { bien: modelData.estado === "ok"; texto: modelData.estado === "ok" ? "Funciona" : "No responde" }
            }
        }
        Fila {
            visible: (p.d.servidores || []).length === 0
            iconoCuadro: "servidores"; colorCuadro: "#5B6CFF"
            titulo: "Aún no has añadido ninguno"
            subtitulo: "Cuando tengas tu VPS con n8n, añádelo aquí"
        }
    }
    Row {
        anchors.right: parent.right
        Boton { texto: "Añadir o cambiar servidores…"; onPulsado: aj.hacer("servidores-editar", [p.d.config || ""]) }
    }
}
