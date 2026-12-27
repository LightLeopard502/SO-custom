import QtQuick
import QtQuick.Window
import QtQuick.Effects
import Aurora

// Ventana «Aspecto» de Aurora: modo claro/oscuro, estilo de iconos y dock, sin terminal.
Window {
    id: ventana
    width: 820; height: 1000
    minimumWidth: 700; minimumHeight: 560
    visible: true
    title: "Aspecto de Aurora"

    // colores del estilo común de Aurora (los mismos que el centro de control y el indicador)
    readonly property bool o: aspecto.oscuro
    readonly property bool sinGrafica: GraphicsInfo.api === GraphicsInfo.Software
    Binding { target: Estilo; property: "oscuro"; value: aspecto.oscuro }
    readonly property color cFondo: Estilo.fondo
    readonly property color cTarjeta: o ? Qt.rgba(1, 1, 1, 0.05) : "#FFFFFF"
    readonly property color cBorde: Estilo.borde
    readonly property color cTexto: Estilo.texto
    readonly property color cSuave: Estilo.suave
    readonly property color cAcento: Estilo.acento
    readonly property color cHover: Estilo.hover
    color: cFondo
    Behavior on color { ColorAnimation { duration: 300 } }

    component Titulo: Text {
        color: ventana.cTexto; font.family: "Inter"; font.pixelSize: 15; font.weight: Font.DemiBold
    }
    component Nota: Text {
        color: ventana.cSuave; font.family: "Inter"; font.pixelSize: 13; wrapMode: Text.WordWrap
    }
    component Seccion: Rectangle {
        default property alias contenido: col.data
        width: parent.width; height: col.implicitHeight + 40
        radius: Estilo.radioTarjeta; color: ventana.cTarjeta; border.color: ventana.cBorde
        Column { id: col; x: 20; y: 20; width: parent.width - 40; spacing: 14 }
    }

    // Tarjeta para elegir una opción con su dibujo encima y el nombre debajo
    component Opcion: Item {
        id: op
        property bool elegida: false
        property string nombre
        property string detalle
        default property alias dibujo: marco.data
        signal elegir()
        width: 200; height: 168
        Rectangle {
            id: marco
            width: parent.width; height: 118; radius: 14; clip: true
            color: "transparent"
            border.width: 0
            // esquinas redondeadas con máscara si hay gráfica; sin gráfica (máquina virtual) se tapan
            // las esquinas con un marco del color de la tarjeta, que también queda bien
            layer.enabled: !ventana.sinGrafica
            layer.effect: MultiEffect {
                maskEnabled: true; maskSource: mascara
            }
        }
        Rectangle {
            visible: ventana.sinGrafica
            x: -8; y: -8; width: marco.width + 16; height: marco.height + 16; radius: 22
            color: "transparent"; border.width: 8; border.color: Qt.tint(ventana.cFondo, ventana.cTarjeta)
        }
        Item {
            id: mascara; visible: false; layer.enabled: true
            width: marco.width; height: marco.height
            Rectangle { anchors.fill: parent; radius: 14 }
        }
        Rectangle {   // anillo de selección
            x: -4; y: -4; width: marco.width + 8; height: marco.height + 8; radius: 17
            color: "transparent"; border.width: 3
            border.color: op.elegida ? ventana.cAcento : (zona.containsMouse ? ventana.cBorde : "transparent")
            Behavior on border.color { ColorAnimation { duration: 160 } }
        }
        Rectangle {
            x: 0; y: 0; width: marco.width; height: marco.height; radius: 14
            color: "transparent"; border.color: ventana.cBorde
        }
        Text {
            y: marco.height + 12; width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: op.nombre; color: op.elegida ? ventana.cAcento : ventana.cTexto
            font.family: "Inter"; font.pixelSize: 14; font.weight: op.elegida ? Font.DemiBold : Font.Medium
        }
        Text {
            y: marco.height + 31; width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: op.detalle; color: ventana.cSuave; font.family: "Inter"; font.pixelSize: 12
            elide: Text.ElideRight
        }
        MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: op.elegir() }
    }

    // Mini escritorio: fondo + barra de arriba + ventana + dock
    component MiniEscritorio: Item {
        property bool oscuro: false
        anchors.fill: parent
        Image {
            anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
            source: parent.oscuro ? aspecto.fondoOscuro : aspecto.fondoClaro
            sourceSize.width: 400
        }
        Rectangle { width: parent.width; height: 9; color: parent.oscuro ? Qt.rgba(0, 0, 0, 0.35) : Qt.rgba(1, 1, 1, 0.45) }
        Rectangle {
            x: 26; y: 22; width: parent.width - 52; height: 66; radius: 7
            color: parent.oscuro ? "#24232F" : "#FBFBFE"
            border.color: parent.oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08)
            Row {
                x: 7; y: 6; spacing: 4
                Repeater { model: ["#FF5F57", "#FEBC2E", "#28C840"]; Rectangle { width: 6; height: 6; radius: 3; color: modelData } }
            }
            Column {
                x: 12; y: 22; spacing: 6
                Rectangle { width: 90; height: 5; radius: 2.5; color: parent.parent.parent.oscuro ? Qt.rgba(1, 1, 1, 0.5) : Qt.rgba(0, 0, 0, 0.45) }
                Rectangle { width: 120; height: 5; radius: 2.5; color: parent.parent.parent.oscuro ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.15) }
                Rectangle { width: 70; height: 5; radius: 2.5; color: parent.parent.parent.oscuro ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.15) }
            }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 20
            width: 86; height: 14; radius: 5
            color: parent.oscuro ? Qt.rgba(0.1, 0.1, 0.15, 0.6) : Qt.rgba(1, 1, 1, 0.55)
        }
    }

    Flickable {
        id: hoja
        anchors.fill: parent
        contentHeight: contenido.implicitHeight + 64
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: contenido
            x: Math.max(28, (hoja.width - 700) / 2); y: 30
            width: Math.min(700, hoja.width - 56)
            spacing: 18

            Row {
                spacing: 14
                Image {
                    width: 48; height: 48; sourceSize: Qt.size(96, 96); mipmap: true
                    source: (aspecto.previas["normal"] || [])[3] || ""
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { text: "Aspecto de Aurora"; color: ventana.cTexto; font.family: "Sora"; font.pixelSize: 24; font.weight: Font.DemiBold }
                    Nota { text: "Cómo se ve Aurora. Los cambios se aplican al momento." }
                }
            }

            // ---------- Modo ----------
            Seccion {
                Titulo { text: "Modo" }
                Row {
                    spacing: 24
                    Opcion {
                        nombre: "Claro"; detalle: "Siempre claro"
                        elegida: aspecto.modo === "claro"; onElegir: aspecto.ponerModo("claro")
                        MiniEscritorio { oscuro: false }
                    }
                    Opcion {
                        nombre: "Oscuro"; detalle: "Siempre oscuro"
                        elegida: aspecto.modo === "oscuro"; onElegir: aspecto.ponerModo("oscuro")
                        MiniEscritorio { oscuro: true }
                    }
                    Opcion {
                        nombre: "Automático"; detalle: "Claro de día, oscuro de noche"
                        elegida: aspecto.modo === "auto"; onElegir: aspecto.ponerModo("auto")
                        MiniEscritorio { oscuro: false }
                        Item {
                            x: parent.width / 2; width: parent.width / 2; height: parent.height; clip: true
                            MiniEscritorio { oscuro: true; anchors.fill: undefined; x: -parent.x; width: 200; height: 118 }
                        }
                    }
                }
                Item {
                    width: parent.width; height: visible ? 40 : 0
                    visible: aspecto.modo === "auto"
                    Row {
                        anchors.verticalCenter: parent.verticalCenter; spacing: 12
                        Nota { text: "Claro desde las"; anchors.verticalCenter: parent.verticalCenter }
                        Hora { valor: aspecto.claroDesde; onCambiar: (v) => aspecto.ponerHoras(v, aspecto.oscuroDesde) }
                        Nota { text: "   Oscuro desde las"; anchors.verticalCenter: parent.verticalCenter }
                        Hora { valor: aspecto.oscuroDesde; onCambiar: (v) => aspecto.ponerHoras(aspecto.claroDesde, v) }
                    }
                }
            }

            // ---------- Iconos ----------
            Seccion {
                Titulo { text: "Iconos de las apps" }
                Row {
                    spacing: 24
                    Repeater {
                        model: [
                            { id: "normal", nombre: "Color", detalle: "Cada app con sus colores" },
                            { id: "tintado", nombre: "Tintado", detalle: "Todas del mismo color" },
                            { id: "cristal", nombre: "Cristal", detalle: "Translúcidos, en un tono" }
                        ]
                        Opcion {
                            required property var modelData
                            nombre: modelData.nombre; detalle: modelData.detalle
                            elegida: aspecto.estilo === modelData.id
                            onElegir: aspecto.ponerIconos(modelData.id)
                            Image {
                                anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                source: ventana.o ? aspecto.fondoOscuro : aspecto.fondoClaro; sourceSize.width: 400
                            }
                            Grid {
                                anchors.centerIn: parent; columns: 2; spacing: 10
                                Repeater {
                                    model: aspecto.previas[modelData.id] || []
                                    Image {
                                        required property string modelData
                                        width: 42; height: 42; sourceSize: Qt.size(84, 84); mipmap: true
                                        source: modelData; smooth: true
                                    }
                                }
                            }
                        }
                    }
                }
                Item {
                    width: parent.width; height: 34
                    opacity: aspecto.estilo === "tintado" ? 1 : 0.45
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Row {
                        anchors.verticalCenter: parent.verticalCenter; spacing: 12
                        Nota { text: "Color del tintado"; anchors.verticalCenter: parent.verticalCenter; width: 130 }
                        Repeater {
                            model: aspecto.colores
                            Item {
                                required property var modelData
                                width: 30; height: 30
                                readonly property bool elegido: aspecto.color === modelData.hex.toUpperCase()
                                Rectangle {
                                    anchors.centerIn: parent; width: 30; height: 30; radius: 15
                                    color: "transparent"; border.width: 2
                                    border.color: parent.elegido ? ventana.cTexto : "transparent"
                                }
                                Rectangle {
                                    anchors.centerIn: parent; width: 22; height: 22; radius: 11
                                    color: modelData.hex
                                    border.color: Qt.rgba(0, 0, 0, 0.12)
                                    scale: zc.containsMouse ? 1.12 : 1
                                    Behavior on scale { NumberAnimation { duration: 120 } }
                                }
                                MouseArea {
                                    id: zc; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { aspecto.ponerColor(modelData.hex); if (aspecto.estilo !== "tintado") aspecto.ponerIconos("tintado") }
                                }
                            }
                        }
                    }
                }
            }

            // ---------- Cristal ----------
            Seccion {
                Column {
                    width: parent.width; spacing: 5
                    Titulo { text: "Cristal" }
                    Nota { width: parent.width; text: "Cuánto se ve el fondo a través de la barra, el dock, los paneles y los menús." }
                }
                MuestraCristal {
                    width: parent.width
                    fondo: aspecto.oscuro ? aspecto.fondoOscuro : aspecto.fondoClaro
                    oscuro: aspecto.oscuro; nivel: regulador.local / 100
                }
                ReguladorCristal {
                    id: regulador
                    width: parent.width
                    valor: aspecto.cristal
                    onSoltar: (v) => aspecto.ponerCristal(v)
                }
            }

            // ---------- Fondo ----------
            Seccion {
                Titulo { text: "Fondo de pantalla" }
                Row {
                    spacing: 24
                    Opcion {
                        nombre: "Dinámico"; detalle: "La luz cambia con la hora"
                        elegida: aspecto.fondo === "dinamico"; onElegir: aspecto.ponerFondo("dinamico")
                        // 4 franjas: amanecer, mediodía, atardecer y noche
                        Row {
                            anchors.fill: parent
                            Repeater {
                                model: aspecto.momentos
                                Item {
                                    required property string modelData
                                    required property int index
                                    width: parent.width / 4; height: parent.height; clip: true
                                    Image {
                                        x: -index * parent.width; width: parent.width * 4; height: parent.height
                                        fillMode: Image.PreserveAspectCrop; asynchronous: true
                                        source: parent.modelData; sourceSize.width: 480
                                    }
                                }
                            }
                        }
                    }
                    Opcion {
                        nombre: "Clásico"; detalle: "Aurora boreal, de día y de noche"
                        elegida: aspecto.fondo !== "dinamico"; onElegir: aspecto.ponerFondo("clasico")
                        Image {
                            anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
                            source: aspecto.fondoClasico; sourceSize.width: 400
                        }
                    }
                }
                Nota {
                    width: parent.width
                    visible: aspecto.fondo === "dinamico"
                    text: "Un paisaje de Aurora que pasa poco a poco del amanecer a la noche (y con aurora boreal de madrugada). También se ve en la pantalla de bloqueo."
                }
            }

            // ---------- Dock ----------
            Seccion {
                Titulo { text: "Dock" }
                Row {
                    spacing: 24
                    Repeater {
                        model: [
                            { id: "inteligente", nombre: "Inteligente", detalle: "Se aparta si una ventana lo tapa", dock: 1 },
                            { id: "ocultar", nombre: "Escondido", detalle: "Sale al llevar el ratón abajo", dock: 0 },
                            { id: "fijo", nombre: "Siempre visible", detalle: "Nunca se esconde", dock: 2 }
                        ]
                        Opcion {
                            required property var modelData
                            nombre: modelData.nombre; detalle: modelData.detalle
                            elegida: aspecto.dock === modelData.id
                            onElegir: aspecto.ponerDock(modelData.id)
                            MiniEscritorio { oscuro: ventana.o }
                            // la ventana tapa el dock (inteligente/escondido) o queda por encima (fijo)
                            Rectangle {
                                visible: modelData.dock !== 2
                                x: 26; y: 30; width: parent.width - 52; height: 88; radius: 7
                                color: ventana.o ? "#24232F" : "#FBFBFE"
                                border.color: ventana.o ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08)
                            }
                            Rectangle {   // el dock
                                visible: modelData.dock !== 0
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: modelData.dock === 1 ? parent.height - 8 : parent.height - 20
                                width: 86; height: 14; radius: 5
                                color: ventana.o ? Qt.rgba(0.2, 0.2, 0.28, 0.85) : Qt.rgba(1, 1, 1, 0.85)
                                border.color: ventana.cBorde
                                Row {
                                    anchors.centerIn: parent; spacing: 4
                                    Repeater { model: ["#4F9BFF", "#A58BFF", "#3CC8E6", "#FF9F43", "#4CC38A"]
                                        Rectangle { width: 9; height: 9; radius: 2.5; color: modelData } }
                                }
                            }
                            Rectangle {   // pista: el ratón abajo
                                visible: modelData.dock !== 2
                                anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 3
                                width: 40; height: 3; radius: 1.5; color: ventana.cAcento; opacity: 0.8
                            }
                        }
                    }
                }
            }

            Nota {
                width: parent.width
                text: "También desde la terminal: aurora-tema, aurora-iconos, aurora-cristal, aurora-fondo y aurora-dock."
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    // Selector de hora: −  08:00  +
    component Hora: Rectangle {
        id: h
        property int valor: 8
        signal cambiar(int v)
        width: 128; height: 34; radius: 17
        color: ventana.cHover; border.color: ventana.cBorde
        Text {
            anchors.centerIn: parent
            text: (h.valor < 10 ? "0" : "") + h.valor + ":00"
            color: ventana.cTexto; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Medium
            font.features: { "tnum": 1 }
        }
        Repeater {
            model: [-1, 1]
            Rectangle {
                required property int modelData
                x: modelData < 0 ? 3 : h.width - 31; y: 3; width: 28; height: 28; radius: 14
                color: zh.containsMouse ? ventana.cHover : "transparent"
                Text { anchors.centerIn: parent; text: modelData < 0 ? "−" : "+"; color: ventana.cTexto; font.pixelSize: 17 }
                MouseArea { id: zh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: h.cambiar((h.valor + modelData + 24) % 24) }
            }
        }
    }
}
