import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "general"
    Tarjeta {
        width: parent.width
        Item {
            width: parent.width; height: 170
            Column {
                anchors.centerIn: parent; spacing: 8
                IconoCuadro { anchors.horizontalCenter: parent.horizontalCenter; nombre: "auraxia"; lado: 60; colores: ventana.degradadoAuraxia }
                Texto { anchors.horizontalCenter: parent.horizontalCenter; text: "Aurora"; font.family: "Sora"; font.weight: Font.DemiBold; font.pixelSize: 22 }
                Texto { anchors.horizontalCenter: parent.horizontalCenter; color: Estilo.suave; font.pixelSize: 13
                    text: (p.d.version ? "Versión del " + p.d.version + " · " : "") + (p.d.sistema || "") }
            }
        }
    }
    Grupo {
        titulo: "Este equipo"
        Fila { titulo: "Nombre"; Texto { text: p.d.equipo || ""; color: Estilo.suave } }
        Fila { titulo: "Procesador"; Texto { text: p.d.cpu || ""; color: Estilo.suave } }
        Fila { titulo: "Gráfica"; Texto { text: p.d.gpu || ""; color: Estilo.suave } }
        Fila { titulo: "Memoria (RAM)"; Texto { text: (p.d.ram || 0) + " GB"; color: Estilo.suave } }
        Fila {
            titulo: "Disco"
            subtitulo: (p.d.discoUsado || 0) + " GB usados de " + (p.d.discoTotal || 0) + " GB"
            Item {
                width: 220; height: 8; anchors.verticalCenter: parent.verticalCenter
                Forma { anchors.fill: parent; relleno: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0.08, 0.08, 0.16, 0.10) }
                Forma { width: Math.max(height, parent.width * (p.d.discoPct || 0) / 100); height: parent.height
                    horizontal: true; colores: ["#3FE0FF", "#8B5CFF"] }
            }
        }
    }
    Grupo {
        titulo: "Programas"
        Fila { titulo: "Escritorio (Plasma)"; Texto { text: p.d.plasma || ""; color: Estilo.suave } }
        Fila { titulo: "Núcleo (Linux)"; Texto { text: p.d.nucleo || ""; color: Estilo.suave } }
    }
}
