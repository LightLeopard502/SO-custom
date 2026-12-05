import QtQuick
import QtQuick.Effects

// Centro de avisos de Aurora (lo de dentro de la ventanita de la campana, maqueta 2).
// Solo usa QtQuick: así se puede probar fuera de Plasma. main.qml le pasa los datos de la isla
// (avisos.py) y recoge las acciones.
Item {
    id: panel
    property var datos: ({})
    property bool hayServidor: true
    property bool oscuro: false
    property color acento: "#7B4DFF"
    signal accion(string que, var valor)

    readonly property color cTexto: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color cSuave: oscuro ? Qt.rgba(0.92, 0.91, 1, 0.64) : "#5F5E78"
    readonly property color cTenue: oscuro ? Qt.rgba(0.92, 0.91, 1, 0.42) : Qt.rgba(0.086, 0.082, 0.17, 0.45)
    readonly property color cCaja: oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.48)
    readonly property color cCaja2: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.70)
    readonly property color cRaya: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0.086, 0.082, 0.17, 0.10)

    readonly property int ancho: 344
    implicitWidth: ancho + 28
    implicitHeight: Math.min(columna.implicitHeight + 28, 640)

    // grupos abiertos ("HOY|WhatsApp": true)
    property var abiertos: ({})
    function alternar(clave) { var a = Object.assign({}, abiertos); a[clave] = !a[clave]; abiertos = a }

    // HOY / AYER / ANTES → grupos por app (el más nuevo primero)
    readonly property var secciones: {
        var lista = (datos && datos.lista) || []
        var ahora = new Date()
        var hoy0 = new Date(ahora.getFullYear(), ahora.getMonth(), ahora.getDate()).getTime() / 1000
        var res = [], porTitulo = {}
        for (var i = 0; i < lista.length; i++) {
            var a = lista[i]
            var sec = a.t >= hoy0 ? "HOY" : (a.t >= hoy0 - 86400 ? "AYER" : "ANTES")
            if (!porTitulo[sec]) { porTitulo[sec] = { titulo: sec, grupos: [], porApp: {} }; res.push(porTitulo[sec]) }
            var s = porTitulo[sec]
            if (!s.porApp[a.app]) { s.porApp[a.app] = { app: a.app, icono: a.icono, items: [] }; s.grupos.push(s.porApp[a.app]) }
            s.porApp[a.app].items.push(a)
        }
        return res
    }

    // ---------- piezas ----------
    component Boton: Rectangle {
        id: b
        property string texto
        property string icono
        signal pulsado()
        height: 26; radius: 13
        width: (texto ? et.implicitWidth + 20 : 0) + (icono ? 14 + (texto ? 6 : 6) : 0) + (texto ? 0 : 6)
        color: zb.containsMouse ? panel.cCaja2 : panel.cCaja
        Row {
            anchors.centerIn: parent; spacing: 6
            Glifo { visible: !!b.icono; que: b.icono; lado: 14; tinta: panel.cTexto; anchors.verticalCenter: parent.verticalCenter }
            Text { id: et; visible: !!b.texto; text: b.texto; color: panel.cTexto; anchors.verticalCenter: parent.verticalCenter
                   font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
        }
        MouseArea { id: zb; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.pulsado() }
    }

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
            Glifo { anchors.centerIn: parent; que: parent.parent.propio; lado: parent.width * 0.62; tinta: "white"; grosor: 2.2 }
        }
        Image {
            visible: parent.propio === ""
            anchors.fill: parent
            sourceSize: Qt.size(parent.lado * 2, parent.lado * 2)
            source: parent.propio !== "" || !parent.icono ? ""
                  : (parent.icono.indexOf("/") === 0 ? "file://" + parent.icono : "image://icon/" + parent.icono)
            smooth: true; mipmap: true
        }
    }

    component Avatar: Item {
        property string imagen
        property string nombre
        property real lado: 36
        width: lado; height: lado
        readonly property string iniciales: {
            var p = (nombre || "").replace(/[^A-Za-zÀ-ÿ\s]/g, " ").trim().split(/\s+/)
            return ((p[0] || "?").charAt(0) + (p.length > 1 ? p[1].charAt(0) : "")).toUpperCase()
        }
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
            id: foto; visible: false; anchors.fill: parent
            source: parent.imagen ? "file://" + parent.imagen : ""
            sourceSize: Qt.size(parent.lado * 2, parent.lado * 2)
            fillMode: Image.PreserveAspectCrop; smooth: true; mipmap: true
        }
        Rectangle { id: mascara; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
        MultiEffect {
            visible: !!parent.imagen; anchors.fill: parent; source: foto
            maskEnabled: true; maskSource: mascara; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
        }
    }

    // una notificación (dentro de un grupo, o sola)
    component Fila: Item {
        id: f
        property var a: ({})
        property bool cabecera: true
        property int cuantos: 1
        property bool abierto: false
        signal pulsada()
        readonly property bool conPersona: !!a.imagen || /whatsapp|telegram|mensajes|telefono/i.test(a.icono || "")
        width: panel.ancho
        height: contenido.implicitHeight + 24
        Rectangle { anchors.fill: parent; radius: 14; color: zf.containsMouse ? panel.cCaja2 : panel.cCaja
                    Behavior on color { ColorAnimation { duration: 120 } } }
        MouseArea { id: zf; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: f.pulsada() }
        Column {
            id: contenido
            x: 13; y: 12; width: parent.width - 26; spacing: 9
            Item {
                visible: f.cabecera
                width: parent.width; height: 18
                IconoApp { id: ic; icono: f.a.icono || ""; lado: 18; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    anchors.left: ic.right; anchors.leftMargin: 7; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Text { text: f.a.app || ""; color: panel.cSuave; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold
                           anchors.verticalCenter: parent.verticalCenter }
                    Rectangle { visible: f.cuantos > 1; height: 16; width: nc.implicitWidth + 12; radius: 8; color: panel.cCaja2
                                anchors.verticalCenter: parent.verticalCenter
                        Text { id: nc; anchors.centerIn: parent; text: f.cuantos; color: panel.cSuave
                               font.family: "Inter"; font.pixelSize: 11; font.weight: Font.DemiBold } }
                }
                Text { anchors.right: quitar.visible ? quitar.left : parent.right; anchors.rightMargin: quitar.visible ? 8 : 0
                       anchors.verticalCenter: parent.verticalCenter
                       text: f.a.cuando || ""; color: panel.cTenue; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                Rectangle {
                    id: quitar
                    visible: zf.containsMouse || zq.containsMouse
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: 20; height: 20; radius: 10; color: panel.cCaja2
                    Glifo { anchors.centerIn: parent; que: "x"; lado: 11; grosor: 2; tinta: panel.cSuave }
                    MouseArea { id: zq; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true
                                onClicked: f.cuantos > 1 && !f.abierto ? panel.accion("borrar-app", f.a.app) : panel.accion("borrar", f.a.id) }
                }
            }
            Row {
                width: parent.width; spacing: 11
                Avatar { visible: f.conPersona; imagen: f.a.imagen || ""; lado: 36
                         nombre: /llamada/i.test(f.a.titulo || "") ? (f.a.texto || "") : (f.a.titulo || "")
                         anchors.verticalCenter: parent.verticalCenter }
                Column {
                    width: parent.width - (f.conPersona ? 47 : 0) - (llamar.visible ? 40 : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text { width: parent.width; elide: Text.ElideRight; color: panel.cTexto
                           text: f.cuantos > 1 && !f.abierto && /llamada/i.test(f.a.titulo || "")
                                 ? f.cuantos + " llamadas perdidas" : (f.a.titulo || "")
                           font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
                    Text { width: parent.width; visible: text !== ""; text: f.a.texto || ""; color: panel.cSuave
                           wrapMode: Text.Wrap; maximumLineCount: f.cabecera && f.cuantos > 1 && !f.abierto ? 1 : 3
                           elide: Text.ElideRight; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
                }
                // devolver la llamada (si la app del móvil manda ese botón)
                Rectangle {
                    id: llamar
                    readonly property var acc: (f.a.acciones || []).length > 0 && /llam|call/i.test(f.a.acciones[0][1]) ? f.a.acciones[0] : null
                    visible: acc !== null
                    width: 30; height: 30; radius: 15; color: "#30c85a"
                    anchors.verticalCenter: parent.verticalCenter
                    Glifo { anchors.centerIn: parent; que: "telefono"; lado: 15; tinta: "white" }
                    MouseArea { anchors.fill: parent; onClicked: panel.accion("boton", f.a.id + " " + llamar.acc[0]) }
                }
            }
        }
    }

    // ---------- el panel ----------
    Column {
        id: columna
        x: 14; y: 14; width: panel.ancho
        spacing: 0

        // cabecera
        Item {
            width: parent.width; height: 30
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Notificaciones"; color: panel.cTexto
                   font.family: "Sora"; font.pixelSize: 19; font.weight: Font.DemiBold }
            Row {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Boton { visible: lista.count > 0; texto: "Borrar todo"; icono: "borrar"; onPulsado: panel.accion("borrar-todo", "") }
                Boton { icono: "ajuste"; width: 26; onPulsado: panel.accion("ajustes", "") }
            }
        }
        Item { width: 1; height: 14 }

        // No molestar
        Rectangle {
            width: parent.width; height: 56; radius: 14; color: panel.cCaja
            Forma { id: luna; x: 12; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radio: 14
                    colores: ["#8b7bff", "#5b4dff"]
                    Glifo { anchors.centerIn: parent; que: "luna"; lado: 15; tinta: "white"; grosor: 1.8 } }
            Column {
                anchors.left: luna.right; anchors.leftMargin: 11; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 110; spacing: 1
                Text { text: "No molestar"; color: panel.cTexto; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text { width: parent.width; text: panel.datos.nm ? "Los avisos esperan aquí sin salir" : "Se pone solo en examen y en el cine"
                       color: panel.cTenue; elide: Text.ElideRight; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
            }
            Rectangle {       // interruptor
                anchors.right: parent.right; anchors.rightMargin: 13; anchors.verticalCenter: parent.verticalCenter
                width: 38; height: 22; radius: 11
                color: panel.datos.nm ? panel.acento : panel.cCaja2
                border.color: panel.datos.nm ? "transparent" : panel.cRaya
                Behavior on color { ColorAnimation { duration: 180 } }
                Rectangle { width: 18; height: 18; radius: 9; color: "white"; y: 2
                            x: panel.datos.nm ? 18 : 2; Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: panel.accion("nm", panel.datos.nm ? "off" : "on") }
            }
        }

        // sin avisos
        Item {
            visible: lista.count === 0
            width: parent.width; height: 150
            Column {
                anchors.centerIn: parent; spacing: 8
                Glifo { anchors.horizontalCenter: parent.horizontalCenter; que: "campana"; lado: 30; tinta: panel.cTenue; grosor: 1.5 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; color: panel.cSuave
                       text: panel.hayServidor ? "No tienes avisos" : "Los avisos no están en marcha"
                       font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
                Text { anchors.horizontalCenter: parent.horizontalCenter; color: panel.cTenue; visible: !panel.hayServidor
                       text: "Se ponen al volver a entrar en la sesión"; font.family: "Inter"; font.pixelSize: 12 }
            }
        }

        // la lista
        Flickable {
            id: desliza
            visible: lista.count > 0
            width: parent.width
            height: Math.min(contenidoLista.implicitHeight, 640 - 28 - 30 - 14 - 56)
            contentHeight: contenidoLista.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: contenidoLista
                width: parent.width
                Repeater {
                    id: lista
                    model: panel.secciones
                    delegate: Column {
                        id: seccion
                        required property var modelData
                        width: panel.ancho
                        Text { leftPadding: 4; topPadding: 16; bottomPadding: 8; text: seccion.modelData.titulo
                               color: panel.cTenue; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold
                               font.letterSpacing: 0.4 }
                        Repeater {
                            model: seccion.modelData.grupos
                            delegate: Column {
                                id: grupo
                                required property var modelData
                                readonly property string clave: seccion.modelData.titulo + "|" + modelData.app
                                readonly property bool abierto: !!panel.abiertos[clave] && modelData.items.length > 1
                                width: panel.ancho
                                bottomPadding: 8
                                spacing: 6
                                // abierto: cabecera «App · Mostrar menos»
                                Item {
                                    visible: grupo.abierto
                                    width: parent.width; height: 22
                                    Text { x: 4; anchors.verticalCenter: parent.verticalCenter; text: grupo.modelData.app; color: panel.cTexto
                                           font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
                                    Boton { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                            texto: "Mostrar menos"; icono: "arriba"; height: 22; onPulsado: panel.alternar(grupo.clave) }
                                }
                                // cerrado: la más nueva con el montón de cartas debajo
                                Item {
                                    visible: !grupo.abierto
                                    width: parent.width
                                    height: primera.height + (grupo.modelData.items.length > 2 ? 12 : grupo.modelData.items.length > 1 ? 6 : 0)
                                    // solo asoma lo de debajo de la tarjeta (las de cristal se transparentan)
                                    Item { visible: grupo.modelData.items.length > 2; x: 20; width: parent.width - 40; height: 6
                                           y: primera.height + 6; clip: true
                                        Rectangle { y: -14; width: parent.width; height: 20; radius: 10; color: panel.cCaja; opacity: 0.6 } }
                                    Item { visible: grupo.modelData.items.length > 1; x: 9; width: parent.width - 18; height: 6
                                           y: primera.height; clip: true
                                        Rectangle { y: -14; width: parent.width; height: 20; radius: 12; color: panel.cCaja2; opacity: 0.9 } }
                                    Fila {
                                        id: primera
                                        a: grupo.modelData.items[0]
                                        cuantos: grupo.modelData.items.length
                                        onPulsada: grupo.modelData.items.length > 1 ? panel.alternar(grupo.clave) : panel.accion("abrir", a.id)
                                    }
                                }
                                Repeater {
                                    model: grupo.abierto ? grupo.modelData.items : []
                                    delegate: Fila {
                                        required property var modelData
                                        a: modelData
                                        abierto: true
                                        onPulsada: panel.accion("abrir", a.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
