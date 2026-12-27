import QtQuick
import Aurora
import "."

// Qué puede usar cada app: a la izquierda qué (micro, cámara...), a la derecha las apps que lo usan.
Column {
    id: q
    property var datos: ({})         // {micro: [{id, nombre, icono, uso, ahora, si, sePuede, alAbrir}], ...}
    signal cambiar(string que, string app, bool si)
    width: parent ? parent.width : 700
    spacing: 14
    readonly property var ques: [["micro", "Micrófono", "#FF9F0A", "micro"], ["camara", "Cámara", "#34C759", "camara"],
                                 ["pantalla", "Grabar la pantalla", "#FF453A", "pantalla"], ["documentos", "Documentos", "#2E8BFF", "carpeta"]]
    property int elegido: 0
    readonly property string que: ques[elegido][0]
    readonly property var apps: datos[que] || []

    Texto {
        x: 4; width: parent.width - 8; wrapMode: Text.WordWrap; elide: Text.ElideNone
        font.pixelSize: 13; color: Estilo.suave
        text: "Qué puede usar cada app. La isla te enseña quién lo usa ahora."
    }
    Row {
        width: parent.width; spacing: 16
        Tarjeta {
            id: izq
            width: 232; radius: 16
            Item {
                width: parent.width; height: q.ques.length * 46 + 12
                Rectangle {      // lo elegido: se desliza de uno a otro
                    x: 6; width: parent.width - 12; height: 46; radius: 11
                    y: 6 + q.elegido * 46
                    color: Estilo.oscuro ? Qt.rgba(0.545, 0.36, 1, 0.26) : Qt.rgba(0.486, 0.302, 1, 0.2)
                    Behavior on y { SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.2 } }
                }
                Repeater {
                    model: q.ques
                    Item {
                        required property var modelData
                        required property int index
                        x: 6; y: 6 + index * 46; width: parent.width - 12; height: 46
                        IconoCuadro { x: 10; anchors.verticalCenter: parent.verticalCenter; lado: 26; nombre: modelData[3]; color: modelData[2] }
                        Texto { x: 47; anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; font.weight: Font.Medium }
                        Texto { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                            text: (q.datos[modelData[0]] || []).length; color: Estilo.suave }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: q.elegido = index }
                    }
                }
            }
        }
        Tarjeta {
            width: parent.width - izq.width - 16; radius: 16
            height: Math.max(izq.height, lista.implicitHeight)
            Item {
                width: parent.width; height: Math.max(izq.height, lista.implicitHeight)
                Texto {
                    anchors.centerIn: parent; visible: !q.apps.length; color: Estilo.suave
                    text: q.que === "documentos" ? "Ninguna app Flatpak pide tus documentos" : "Ninguna app lo ha usado todavía"
                }
                Column {
                    id: lista
                    width: parent.width
                    Repeater {
                        model: q.apps
                        Item {
                            id: f
                            required property var modelData
                            required property int index
                            width: lista.width; height: 64
                            // al cambiar de apartado, las apps entran una detrás de otra
                            opacity: 0
                            transform: Translate { id: sube; y: 6 }
                            Component.onCompleted: if (q.nueva) entra.start(); else { opacity = 1; sube.y = 0 }
                            SequentialAnimation { id: entra
                                PauseAnimation { duration: 30 * f.index }
                                ParallelAnimation {
                                    NumberAnimation { target: f; property: "opacity"; to: 1; duration: 200; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: sube; property: "y"; to: 0; duration: 260; easing.type: Easing.OutCubic }
                                }
                            }
                            Rectangle { visible: f.index > 0; width: parent.width; height: 1
                                color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0.08, 0.08, 0.16, 0.08) }
                            Image { x: 17; anchors.verticalCenter: parent.verticalCenter; width: 36; height: 36; sourceSize: Qt.size(72, 72)
                                source: "image://app/" + encodeURIComponent(f.modelData.icono) }
                            Column {
                                x: 66; width: parent.width - x - 76; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                Texto { width: parent.width; text: f.modelData.nombre; font.weight: Font.DemiBold }
                                Texto { width: parent.width; text: f.modelData.uso; font.pixelSize: 12
                                    color: f.modelData.ahora ? (Estilo.oscuro ? "#FFB340" : "#E08600") : Estilo.suave }
                            }
                            Interruptor {
                                anchors.right: parent.right; anchors.rightMargin: 17; anchors.verticalCenter: parent.verticalCenter
                                visible: f.modelData.sePuede
                                activo: f.modelData.si; onCambiar: (v) => q.cambiar(q.que, f.modelData.id, v)
                            }
                            Texto { visible: !f.modelData.sePuede; anchors.right: parent.right; anchors.rightMargin: 17
                                anchors.verticalCenter: parent.verticalCenter; text: "Solo aviso"; color: Estilo.suave; font.pixelSize: 12 }
                        }
                    }
                }
            }
        }
    }
    Texto {
        x: 4; width: parent.width - 8; wrapMode: Text.WordWrap; elide: Text.ElideNone; font.pixelSize: 12; color: Estilo.suave
        visible: text !== ""
        text: q.que === "documentos" ? "Se nota la próxima vez que abras la app. Las apps que no son Flatpak ven los archivos de tu usuario."
            : q.que === "camara" && q.apps.some((a) => !a.sePuede) ? "«Solo aviso»: esa app abre la cámara por su cuenta y no se le puede quitar desde aquí."
            : q.que === "camara" && q.apps.some((a) => a.alAbrir) ? "Se nota la próxima vez que abras la app." : ""
    }
    // solo se anima al cambiar de apartado, no cada vez que se vuelve a leer
    property bool nueva: false
    onElegidoChanged: { nueva = true; quieta.restart() }
    Timer { id: quieta; interval: 400; onTriggered: q.nueva = false }
}
