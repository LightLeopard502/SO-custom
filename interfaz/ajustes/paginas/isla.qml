import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "isla"
    // estilo elegido (se marca al momento; la isla se reinicia sola con el nuevo)
    property string elegido: (p.d.barra && p.d.barra.estilo) || "aurora"
    readonly property var estilos: [
        { clave: "aurora", texto: "Aurora", nota: "Sutil: degradado de Auraxia con brillo lento", pct: 62 },
        { clave: "brasas", texto: "Brasas", nota: "Naranja con chispas y el borde incandescente", pct: 70 },
        { clave: "hierba", texto: "Hierba", nota: "Verde con un punteado que ondula", pct: 55 },
        { clave: "electrica", texto: "Eléctrica", nota: "Azul con el borde en forma de rayo", pct: 66 },
        { clave: "brillo", texto: "Brillo", nota: "Rosa a lila con un resplandor difuminado", pct: 60 },
        { clave: "pixel", texto: "Píxel", nota: "Píxeles gruesos que parpadean", pct: 58 }]
    Grupo {
        titulo: "Barras de progreso"
        nota: "Salen en la isla cuando algo tarda: descargas, instalaciones, Docker, modelos de Ollama..."
        Item {
            width: parent.width; height: rejilla.height + 32
            Grid {
                id: rejilla
                x: 16; y: 16; width: parent.width - 32
                columns: 3; spacing: 10
                readonly property real anchoOp: (width - spacing * 2) / 3
                Repeater {
                    model: p.estilos
                    Rectangle {
                        id: op
                        required property var modelData
                        readonly property bool elegida: p.elegido === modelData.clave
                        width: rejilla.anchoOp; height: 116; radius: 12
                        color: elegida ? Qt.rgba(0.545, 0.36, 1, Estilo.oscuro ? 0.09 : 0.06)
                             : Estilo.oscuro ? Qt.rgba(1, 1, 1, zonaB.containsMouse ? 0.08 : 0.045) : (zonaB.containsMouse ? "#FAFAFF" : "#FFFFFF")
                        border.width: elegida ? 2 : 1
                        border.color: elegida ? "#8B5CFF" : (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0.08, 0.08, 0.16, 0.08))
                        Behavior on color { ColorAnimation { duration: 160 } }
                        // vista previa: un trocito de isla negra con la barra viva
                        Rectangle {
                            x: 10; y: 10; width: parent.width - 20; height: 40; radius: 11; color: "black"
                            BarraViva { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 24 - porc.width - 10; height: 8
                                estilo: op.modelData.clave; valor: op.modelData.pct / 100; vivo: p.visible }
                            Rodillo { id: porc; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                                valor: op.modelData.pct; rueda: false; familia: "Inter"; tam: 12; opacidadPc: 0.55 }
                        }
                        Column {
                            x: 12; y: 60; width: parent.width - 24; spacing: 2
                            Row { spacing: 6
                                Texto { text: op.modelData.texto; font.weight: Font.DemiBold }
                                Texto { visible: op.modelData.clave === "aurora"; text: "· de serie"; font.pixelSize: 12; color: Estilo.acento
                                    anchors.baseline: parent.children[0].baseline } }
                            Texto { width: parent.width; text: op.modelData.nota; font.pixelSize: 12; color: Estilo.suave
                                wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                        }
                        MouseArea { id: zonaB; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { p.elegido = op.modelData.clave; aj.hacer("isla-valor", ["BARRA_ESTILO", op.modelData.clave]) } }
                    }
                }
            }
        }
        Fila {
            titulo: "Textura en movimiento"
            subtitulo: "Si la apagas, la barra conserva el color pero no se mueve"
            Interruptor { activo: !p.d.barra || p.d.barra.mover !== false; onCambiar: (v) => aj.hacer("isla", ["BARRA_MOVER", v]) }
        }
        Fila {
            titulo: "Números que ruedan"
            subtitulo: "El porcentaje gira como un cuentakilómetros"
            Interruptor { activo: !p.d.barra || p.d.barra.rodar !== false; onCambiar: (v) => aj.hacer("isla", ["BARRA_RODAR", v]) }
        }
        Fila {
            titulo: "Quietas en modo juego, cine o con poca batería"
            subtitulo: "Para no restar ni un fotograma"
            Interruptor { activo: !p.d.barra || p.d.barra.quieta !== false; onCambiar: (v) => aj.hacer("isla", ["BARRA_QUIETA", v]) }
        }
    }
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
