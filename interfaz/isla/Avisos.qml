import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import Aurora

// Avisos de Aurora: tarjetas de cristal arriba a la derecha, debajo de la barra (maqueta 1).
// Los datos salen de avisos.py («avisos»): icono de la app, foto o iniciales, título, texto,
// botones y «Responder…». Con el ratón encima no se van. La X la quita de la vista (sigue en
// la campana de la barra).
Item {
    id: raiz
    property int arriba: 0
    Binding { target: Estilo; property: "oscuro"; value: avisos.oscuro }

    readonly property color cTexto: Estilo.texto
    readonly property color cSuave: avisos.oscuro ? Qt.rgba(0.92, 0.91, 1, 0.64) : "#5f5e78"
    readonly property color cTenue: avisos.oscuro ? Qt.rgba(0.92, 0.91, 1, 0.42) : Qt.rgba(0.086, 0.082, 0.17, 0.45)
    readonly property color cCaja: avisos.oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.70)

    // ---------- piezas ----------
    component Glifo: Shape {
        id: gl
        property string que
        property color tinta: raiz.cTexto
        property real lado: 14
        property real grosor: 1.7
        property bool relleno: que === "telefono"
        width: lado; height: lado
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: gl.relleno ? "transparent" : gl.tinta
            fillColor: gl.relleno ? gl.tinta : "transparent"
            strokeWidth: gl.grosor; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            scale: Qt.size(gl.lado / 24, gl.lado / 24)
            PathSvg { path: ({
                "telefono": "M6.6 3.5 H9.2 L10.6 7.5 L8.6 9.1 A11 11 0 0 0 14.9 15.4 L16.5 13.4 L20.5 14.8 V17.4 A2 2 0 0 1 18.3 19.4 A16.5 16.5 0 0 1 4.6 5.7 A2 2 0 0 1 6.6 3.5 Z",
                "mensajes": "M5 5.5 H19 A2 2 0 0 1 21 7.5 V15 A2 2 0 0 1 19 17 H10 L6 20 V17 H5 A2 2 0 0 1 3 15 V7.5 A2 2 0 0 1 5 5.5 Z",
                "correo": "M4.5 6 H19.5 A1.5 1.5 0 0 1 21 7.5 V16.5 A1.5 1.5 0 0 1 19.5 18 H4.5 A1.5 1.5 0 0 1 3 16.5 V7.5 A1.5 1.5 0 0 1 4.5 6 Z M3.5 7 L12 13 L20.5 7",
                "x": "M7 7 L17 17 M17 7 L7 17",
                "enviar": "M3.5 12 L20.5 4.5 L13 20.5 L11 13 Z M11 13 L20.5 4.5",
                "campana": "M6 16 V11 A6 6 0 0 1 18 11 V16 L19.5 18 H4.5 Z M10 20.5 A2.2 2.2 0 0 0 14 20.5"
            })[gl.que] || "" }
        }
    }

    // icono de la app: los del móvil dibujados aquí; el resto del tema de iconos
    component IconoApp: Item {
        property string icono
        property real lado: 18
        width: lado; height: lado
        readonly property string propio: icono.indexOf("aurora:") === 0 ? icono.substring(7) : ""
        Forma {
            visible: parent.propio !== ""
            anchors.fill: parent; radio: parent.lado * 0.28
            colores: parent.propio === "telefono" ? ["#46d97f", "#1fae55"]
                   : parent.propio === "mensajes" ? ["#5ac8fa", "#2f7cf6"] : ["#ff8a65", "#f4511e"]
            Glifo { anchors.centerIn: parent; que: parent.parent.propio; lado: parent.width * 0.62
                    tinta: "white"; grosor: 2.2 }
        }
        Image {
            visible: parent.propio === ""
            anchors.fill: parent
            sourceSize: Qt.size(parent.lado * 2, parent.lado * 2)
            source: parent.propio !== "" || !parent.icono ? ""
                  : (parent.icono.indexOf("/") === 0 ? "file://" + parent.icono : "image://icono/" + parent.icono)
            smooth: true; mipmap: true
        }
    }

    component Avatar: Item {
        property string imagen
        property string nombre
        property real lado: 42
        width: lado; height: lado
        readonly property string iniciales: {
            var p = (nombre || "").replace(/[^A-Za-zÀ-ÿ\s]/g, " ").trim().split(/\s+/)
            return ((p[0] || "?").charAt(0) + (p.length > 1 ? p[1].charAt(0) : "")).toUpperCase()
        }
        // color estable por nombre (como las iniciales de los contactos)
        readonly property var pares: [["#ff7a9a", "#c85cff"], ["#40c9ff", "#5b6cff"], ["#ffb340", "#ff6a3d"],
                                      ["#34d399", "#0ea5a4"], ["#a78bfa", "#6d28d9"]]
        readonly property int tono: { var h = 0; for (var i = 0; i < nombre.length; i++) h = (h * 31 + nombre.charCodeAt(i)) % 997; return h % 5 }
        Forma {
            visible: !parent.imagen
            anchors.fill: parent; radio: width / 2
            colores: parent.pares[parent.tono]
            Text { anchors.centerIn: parent; text: parent.parent.iniciales; color: "white"
                   font.family: "Sora"; font.weight: Font.DemiBold; font.pixelSize: parent.width * 0.36 }
        }
        Image {
            id: foto
            visible: false
            anchors.fill: parent
            source: parent.imagen ? "file://" + parent.imagen : ""
            sourceSize: Qt.size(parent.lado * 2, parent.lado * 2)
            fillMode: Image.PreserveAspectCrop; smooth: true; mipmap: true
        }
        Rectangle { id: mascara; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
        MultiEffect {
            visible: !!parent.imagen
            anchors.fill: parent; source: foto
            maskEnabled: true; maskSource: mascara
            maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
        }
    }

    component Pastilla: Rectangle {
        id: p
        property string texto
        property bool principal: false
        signal pulsado()
        height: 30; radius: 15
        implicitWidth: etiquetaP.implicitWidth + 32
        color: principal ? Estilo.acento : raiz.cCaja
        opacity: zp.pressed ? 0.8 : 1
        Text { id: etiquetaP; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 16); horizontalAlignment: Text.AlignHCenter
               elide: Text.ElideRight; text: p.texto; color: p.principal ? "white" : raiz.cTexto
               font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
        MouseArea { id: zp; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: p.pulsado() }
    }

    // ---------- las tarjetas ----------
    Column {
        id: pila
        x: raiz.width - width - 10
        y: raiz.arriba + 8
        width: 372
        spacing: 10
        onHeightChanged: raiz.actualizarZona()

        Repeater {
            model: avisos.tarjetas
            delegate: Item {
                id: tarjeta
                required property var modelData
                required property int index
                readonly property var a: modelData
                readonly property bool conPersona: !!a.imagen || /whatsapp|telegram|mensajes|telefono/i.test(a.icono)
                property bool escribiendo: false
                width: 372
                height: cuerpo.implicitHeight + 24
                // entra desde la derecha y aparece (Estilo: misma curva que el resto de Aurora)
                opacity: 0; transform: Translate { id: mover; x: 30 }
                Component.onCompleted: entrada.start()
                ParallelAnimation {
                    id: entrada
                    NumberAnimation { target: tarjeta; property: "opacity"; to: 1; duration: Estilo.lenta; easing.type: Estilo.curva }
                    NumberAnimation { target: mover; property: "x"; to: 0; duration: Estilo.lenta; easing.type: Estilo.curva }
                }

                // sombra suave solo por fuera (la tarjeta es translúcida: dentro no debe oscurecer)
                Item {
                    x: -30; y: -30; width: tarjeta.width + 60; height: tarjeta.height + 60
                    layer.enabled: true
                    layer.effect: MultiEffect { maskEnabled: true; maskInverted: true; maskSource: hueco
                                                maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                    RectangularShadow {
                        x: 30; y: 34; width: tarjeta.width; height: tarjeta.height
                        radius: 18; blur: 22; spread: -2
                        color: avisos.oscuro ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(0.08, 0.12, 0.31, 0.20)
                    }
                }
                Item {
                    id: hueco
                    visible: false; layer.enabled: true
                    x: -30; y: -30; width: tarjeta.width + 60; height: tarjeta.height + 60
                    Rectangle { x: 30; y: 30; width: tarjeta.width; height: tarjeta.height; radius: 18; color: "black" }
                }
                // cristal como en la maqueta: translúcido, con lo de detrás difuminado (desenfoque de KWin,
                // lo pide avisos.py). Si KWin no puede difuminar, algo más opaco para que se lea bien.
                Cristal {
                    id: fondo; popup: true; anchors.fill: parent; radius: 18
                    color: avisos.desenfoque
                           ? (avisos.oscuro ? Qt.rgba(0.094, 0.086, 0.165, 0.62) : Qt.rgba(0.98, 0.98, 1, 0.58))
                           : (avisos.oscuro ? Qt.rgba(0.11, 0.10, 0.19, 0.84) : Qt.rgba(0.98, 0.98, 1, 0.86))
                    border.color: avisos.oscuro ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(1, 1, 1, 0.45)
                }

                HoverHandler { id: sobre; onHoveredChanged: avisos.encima(hovered) }
                TapHandler { onTapped: if (!tarjeta.escribiendo) avisos.accion(tarjeta.a.id, "default") }

                Column {
                    id: cuerpo
                    x: 14; y: 12; width: parent.width - 28
                    spacing: 9
                    // cabecera: icono · app · origen ........ cuándo  (x)
                    Item {
                        width: parent.width; height: 20
                        IconoApp { id: ico; icono: tarjeta.a.icono; lado: 18; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            anchors.left: ico.right; anchors.leftMargin: 7; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 120
                            text: tarjeta.a.app + (tarjeta.a.origen ? " · " + tarjeta.a.origen.replace(/^Samsung\s+|Galaxy\s+/gi, "") : "")
                            color: raiz.cSuave; elide: Text.ElideRight
                            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
                        }
                        Text {
                            anchors.right: cerrar.visible ? cerrar.left : parent.right; anchors.rightMargin: cerrar.visible ? 8 : 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: tarjeta.a.cuando; color: raiz.cTenue
                            font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium
                        }
                        Rectangle {
                            id: cerrar
                            visible: sobre.hovered
                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            width: 22; height: 22; radius: 11; color: raiz.cCaja
                            Glifo { anchors.centerIn: parent; que: "x"; lado: 12; grosor: 2; tinta: raiz.cSuave }
                            MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: avisos.cerrarTarjeta(tarjeta.a.id) }
                        }
                    }
                    // persona / título / texto
                    Row {
                        width: parent.width; spacing: 12
                        Avatar {
                            visible: tarjeta.conPersona
                            imagen: tarjeta.a.imagen; lado: 42
                            nombre: /llamada/i.test(tarjeta.a.titulo) ? tarjeta.a.texto : tarjeta.a.titulo
                            anchors.verticalCenter: textos.implicitHeight < 50 ? parent.verticalCenter : undefined
                        }
                        Column {
                            id: textos
                            width: parent.width - (tarjeta.conPersona ? 54 : 0) - (mini.visible ? 54 : 0)
                            spacing: 2
                            Text { width: parent.width; text: tarjeta.a.titulo; color: raiz.cTexto; elide: Text.ElideRight
                                   font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Text { width: parent.width; visible: text !== ""; text: tarjeta.a.texto; color: raiz.cSuave
                                   wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; lineHeight: 1.08
                                   font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
                        }
                        Image {
                            id: mini
                            visible: !!tarjeta.a.miniatura
                            width: 44; height: 44; fillMode: Image.PreserveAspectCrop
                            source: tarjeta.a.miniatura ? "file://" + tarjeta.a.miniatura : ""
                            sourceSize: Qt.size(88, 88)
                        }
                    }
                    // botones de la app
                    Row {
                        visible: (tarjeta.a.acciones || []).length > 0 && !tarjeta.escribiendo
                        readonly property bool uno: (tarjeta.a.acciones || []).length === 1
                        width: uno ? implicitWidth : parent.width; spacing: 8
                        anchors.right: uno ? parent.right : undefined
                        Repeater {
                            model: tarjeta.a.acciones || []
                            Pastilla {
                                required property var modelData
                                required property int index
                                width: (tarjeta.a.acciones || []).length === 1 ? Math.max(84, implicitWidth)
                                     : (cuerpo.width - 8 * ((tarjeta.a.acciones || []).length - 1)) / (tarjeta.a.acciones || []).length
                                texto: modelData[1]; principal: index === 0
                                onPulsado: avisos.accion(tarjeta.a.id, modelData[0])
                            }
                        }
                    }
                    // Responder… (WhatsApp del móvil, Telegram, SMS...)
                    Row {
                        visible: tarjeta.a.responder
                        width: parent.width; spacing: 8
                        Rectangle {
                            width: parent.width - 38; height: 30; radius: 15; color: raiz.cCaja
                            TextInput {
                                id: campo
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                verticalAlignment: TextInput.AlignVCenter
                                color: raiz.cTexto; font.family: "Inter"; font.pixelSize: 13
                                clip: true
                                onActiveFocusChanged: { tarjeta.escribiendo = activeFocus; avisos.escribir(activeFocus) }
                                onAccepted: avisos.responder(tarjeta.a.id, text)
                            }
                            Text { anchors.fill: campo; verticalAlignment: Text.AlignVCenter; visible: !campo.text
                                   text: tarjeta.a.placeholder || "Responder…"; color: raiz.cTenue
                                   font.family: "Inter"; font.pixelSize: 13 }
                            MouseArea { anchors.fill: parent; visible: !campo.activeFocus; onClicked: campo.forceActiveFocus() }
                        }
                        Rectangle {
                            width: 30; height: 30; radius: 15; color: Estilo.acento
                            opacity: campo.text ? 1 : 0.55
                            Glifo { anchors.centerIn: parent; que: "enviar"; lado: 15; tinta: "white"; grosor: 1.9 }
                            MouseArea { anchors.fill: parent; onClicked: avisos.responder(tarjeta.a.id, campo.text) }
                        }
                    }
                }
            }
        }
    }

    function actualizarZona() {
        if (pila.height > 0)
            avisos.zonaRaton(pila.x - 4, pila.y - 4, pila.width + 8, pila.height + 8)
        // zona que KWin difumina: cada tarjeta con sus esquinas redondas
        var zonas = []
        for (var i = 0; i < pila.children.length; i++) {
            var t = pila.children[i]
            if (!t.visible || t.height <= 0 || t.width <= 0 || t.escribiendo === undefined) continue
            var p = t.mapToItem(raiz, 0, 0)
            zonas.push([Math.round(p.x), Math.round(p.y), Math.round(t.width), Math.round(t.height)])
        }
        avisos.zonaCristal(zonas, 18)
    }
    // la tarjeta entra deslizándose y cambia de alto al escribir: la zona difuminada la sigue
    Timer { interval: 60; repeat: true; running: avisos.hayTarjetas; onTriggered: raiz.actualizarZona() }
    onWidthChanged: actualizarZona()
    Connections { target: avisos; function onCambio() { Qt.callLater(raiz.actualizarZona) } }
}
