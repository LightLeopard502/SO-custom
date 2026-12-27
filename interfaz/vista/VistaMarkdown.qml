import QtQuick
import QtQuick.Shapes
import Aurora

// Documento Markdown con las letras de Aurora: títulos, listas, tareas, tablas, citas y código
Item {
    id: v
    property var d: ({})
    Flickable {
        id: hoja
        anchors.fill: parent
        contentHeight: columna.implicitHeight + 80
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: columna
            x: Math.max(32, (parent.width - 640) / 2); y: 38
            width: hoja.width - x * 2
            Repeater {
                model: v.d.trozos || []
                delegate: Column {
                    id: t
                    required property var modelData
                    required property int index
                    readonly property string que: modelData.t
                    width: columna.width
                    topPadding: index === 0 ? 0 : que === "h" ? 24 : que === "punto" ? 6 : 14
                    Loader {
                        width: parent.width
                        sourceComponent: ({ h: titulo, punto: punto, cita: cita, codigo: codigo, tabla: tabla, raya: raya, imagen: imagen })[t.que] || parrafo
                    }
                    Component {
                        id: parrafo
                        Cuerpo { text: t.modelData.x }
                    }
                    Component {
                        id: titulo
                        Cuerpo {
                            text: t.modelData.x
                            font.family: Estilo.letraTitulo; font.weight: Font.DemiBold; lineHeight: 1.15
                            font.pixelSize: [29, 21, 17, 15, 14, 14][t.modelData.n - 1]
                            font.letterSpacing: [-0.9, -0.5, -0.2, 0, 0, 0][t.modelData.n - 1]
                        }
                    }
                    Component {
                        id: punto
                        Item {
                            implicitHeight: linea.implicitHeight
                            readonly property real sangria: t.modelData.n * 22
                            readonly property int hecho: t.modelData.hecho
                            Rectangle {     // viñeta
                                visible: parent.hecho < 0 && !t.modelData.marca
                                x: parent.sangria + 8; y: 10; width: 5; height: 5; radius: 2.5; color: Estilo.suave
                            }
                            Text {          // número
                                visible: !!t.modelData.marca && parent.hecho < 0
                                x: parent.sangria; width: 22; horizontalAlignment: Text.AlignRight
                                text: t.modelData.marca.replace(")", "."); color: Estilo.suave
                                font: linea.font; lineHeight: linea.lineHeight
                            }
                            Rectangle {     // casilla de tarea
                                visible: parent.hecho >= 0
                                x: parent.sangria + 2; y: 4; width: 17; height: 17; radius: 5
                                color: parent.hecho === 1 ? Estilo.acento : "transparent"
                                border.width: 1.4; border.color: parent.hecho === 1 ? Estilo.acento : Estilo.suave
                                Shape {
                                    visible: parent.parent.hecho === 1
                                    anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        strokeColor: "white"; strokeWidth: 1.8; fillColor: "transparent"
                                        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                                        PathSvg { path: "M4.5 8.8 L7.4 11.6 L12.5 5.8" }
                                    }
                                }
                            }
                            Cuerpo { id: linea; x: parent.sangria + 30; width: parent.width - x; text: t.modelData.x }
                        }
                    }
                    Component {
                        id: cita
                        Item {
                            implicitHeight: dicho.implicitHeight
                            Rectangle { width: 3; height: parent.height; radius: 1.5; color: Estilo.apagado }
                            Cuerpo { id: dicho; x: 18; width: parent.width - 18; text: t.modelData.x; color: Estilo.suave }
                        }
                    }
                    Component {
                        id: codigo
                        Rectangle {
                            implicitHeight: letras.implicitHeight + 28; radius: 10; color: "#15141F"
                            Flickable {
                                anchors { fill: parent; leftMargin: 18; rightMargin: 18; topMargin: 14; bottomMargin: 14 }
                                contentWidth: letras.implicitWidth; contentHeight: height; clip: true
                                flickableDirection: Flickable.HorizontalFlick; boundsBehavior: Flickable.StopAtBounds
                                TextEdit {
                                    id: letras
                                    readOnly: true; selectByMouse: false; textFormat: TextEdit.RichText
                                    text: t.modelData.x; color: "#D8D6EA"
                                    font.family: "JetBrains Mono"; font.pixelSize: 13
                                }
                            }
                        }
                    }
                    Component {
                        id: tabla
                        Column {
                            id: marco
                            Repeater {
                                model: t.modelData.filas
                                delegate: Item {
                                    id: fila
                                    required property var modelData
                                    required property int index
                                    width: marco.width; height: celdas.implicitHeight + 18
                                    Row {
                                        id: celdas
                                        y: 9
                                        Repeater {
                                            model: fila.modelData
                                            delegate: Cuerpo {
                                                required property var modelData
                                                width: marco.width / t.modelData.n; rightPadding: 14
                                                text: modelData; font.pixelSize: 14
                                                font.weight: fila.index === 0 ? Font.DemiBold : Font.Normal
                                            }
                                        }
                                    }
                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Estilo.apagado }
                                }
                            }
                        }
                    }
                    Component {
                        id: raya
                        Item { implicitHeight: 13; Rectangle { y: 6; width: parent.width; height: 1; color: Estilo.apagado } }
                    }
                    Component {
                        id: imagen
                        Item {
                            implicitHeight: foto.height
                            Image {
                                id: foto
                                asynchronous: true; mipmap: true; source: t.modelData.x
                                width: Math.min(parent.width, implicitWidth); height: implicitWidth ? width * implicitHeight / implicitWidth : 0
                            }
                        }
                    }
                }
            }
        }
    }
    Barrita { hoja: hoja }
    component Cuerpo: Text {
        width: parent ? parent.width : 0
        wrapMode: Text.Wrap; textFormat: Text.RichText
        color: Estilo.texto; font.family: Estilo.letra; font.pixelSize: 15; lineHeight: 1.4
        onLinkActivated: (l) => vista.enlace(l)
        HoverHandler { cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
    }
}
