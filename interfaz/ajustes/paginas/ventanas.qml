import QtQuick
import QtQuick.Effects
import Aurora
import ".."

Pagina {
    id: p
    pagina: "ventanas"
    readonly property var acciones: [{ clave: "nada", texto: "Nada" }, { clave: "todas", texto: "Todas las ventanas" },
        { clave: "escritorio", texto: "Escritorio" }, { clave: "apps", texto: "Aplicaciones" }, { clave: "bloquear", texto: "Bloquear" }]
    Component.onCompleted: aj.precargar("fondo")

    Grupo {
        titulo: "Esquinas de la pantalla"
        nota: "Lleva el ratón a una esquina para hacer esto."
        Item {
            id: hueco
            width: parent.width; height: 330
            Item {
                id: monitor
                width: 272; height: 170
                anchors.horizontalCenter: parent.horizontalCenter; y: 76
                Rectangle { anchors.fill: parent; anchors.margins: -5; radius: 18; antialiasing: true
                    color: Estilo.oscuro ? "#2B2A3D" : "#16152B" }
                Item {
                    anchors.fill: parent
                    layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: recorte; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                    Rectangle { anchors.fill: parent; color: "#5B6CFF" }
                    Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; smooth: true; mipmap: true
                        source: { const m = (aj.datos.fondo || {}).momentos || []; return Estilo.oscuro ? (m[3] || "") : (m[1] || "") } }
                }
                Item { id: recorte; anchors.fill: parent; visible: false; layer.enabled: true
                    Rectangle { anchors.fill: parent; radius: 13; antialiasing: true } }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height + 5; width: 48; height: 12
                    bottomLeftRadius: 8; bottomRightRadius: 8; antialiasing: true; color: Estilo.oscuro ? "#2B2A3D" : "#16152B" }
            }
            Repeater {
                model: [["ArribaIzquierda", 0, 0], ["ArribaDerecha", 1, 0], ["AbajoIzquierda", 0, 1], ["AbajoDerecha", 1, 1]]
                Item {
                    id: e
                    required property var modelData
                    readonly property string hace: (p.d.esquinas || {})[modelData[0]] || "nada"
                    readonly property bool activa: hace !== "nada"
                    anchors.fill: parent
                    // el punto de la esquina: con color si hace algo
                    Rectangle {
                        width: 14; height: 14; radius: 7; antialiasing: true
                        x: monitor.x + (e.modelData[1] ? monitor.width - 16 : 2); y: monitor.y + (e.modelData[2] ? monitor.height - 16 : 2)
                        color: e.activa ? "#8B5CFF" : "white"
                        scale: e.activa ? 1 : 0.5; opacity: e.activa ? 1 : 0.55
                        Behavior on scale { SpringAnimation { spring: 5.4; damping: 0.3; epsilon: 0.005 } }
                        Behavior on color { ColorAnimation { duration: Estilo.normal } }
                        Behavior on opacity { NumberAnimation { duration: Estilo.normal } }
                    }
                    Selector {
                        anchors.verticalCenter: undefined
                        width: 178; height: 36; radius: 11
                        x: e.modelData[1] ? parent.width - width - 20 : 20; y: e.modelData[2] ? parent.height - height - 20 : 20
                        opciones: p.acciones; actual: e.hace
                        onElegir: (c) => aj.hacer("esquina", [e.modelData[0], c])
                    }
                }
            }
        }
    }
    Grupo {
        titulo: "Ordenar ventanas"
        Fila { titulo: "Todas las ventanas"; subtitulo: "Las enseña a la vez, ordenadas, para elegir una"; Tecla { texto: "Super + Mayús + W" } }
        Fila { titulo: "Colocar una ventana"; subtitulo: "Arrástrala hasta la isla y suéltala en un hueco" }
        Fila { titulo: "Cambiar de ventana"; Tecla { texto: "Alt + Tab" } }
    }
}
