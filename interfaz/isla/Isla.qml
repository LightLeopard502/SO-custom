import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// La isla: una pastilla negra que cambia de tamaño con rebote según lo que pasa.
Item {
    id: raiz

    // estado visible: el que manda la isla, salvo la música, que se abre al pasar el ratón
    property bool encima: zonaRaton.hovered
    property bool abierta: false
    readonly property string vista: (isla.estado === "musica" && abierta) ? "musicaGrande"
                                  : (isla.estado === "reposo" && encima && isla.mostrarEnReposo) ? "reposoEncima"
                                  : isla.estado
    // el contenido nuevo aparece cuando la pastilla ya ha empezado a cambiar de forma
    property string capa: vista
    onVistaChanged: { capa = ""; capaTimer.restart() }
    Timer { id: capaTimer; interval: 190; onTriggered: raiz.capa = raiz.vista }

    onEncimaChanged: {
        if (encima) { cierre.stop(); if (isla.estado === "musica") abierta = true }
        else cierre.restart()
    }
    Timer { id: cierre; interval: 450; onTriggered: raiz.abierta = false }

    // Pequeña (24 px) cabe dentro de la barra de arriba, en el centro, como la isla del Mac;
    // al abrirse crece hacia abajo por encima de todo.
    readonly property var tam: ({
        "reposo":        [112, 24, 12],
        "reposoEncima":  [290, 24, 12],
        "musica":        [300, 24, 12],
        "musicaGrande":  [470, 152, 34],
        "aviso":         [440, 76, 30],
        "volumen":       [310, 24, 12],
        "descarga":      [340, 24, 12],
        "descargaLista": [280, 24, 12],
        "ia":            [310, 24, 12],
        "iaLista":       [420, 76, 30],
        "oculta":        [50, 10, 5]
    })
    // sin nada que enseñar, la isla se encoge y desaparece (y nace de ese punto al volver)
    readonly property bool oculta: vista === "reposo" && !isla.mostrarEnReposo
    readonly property var t: oculta ? tam["oculta"] : (tam[vista] || tam["reposo"])

    // muelle con un pequeño rebote, como en el iPhone
    component Muelle: NumberAnimation { duration: 560; easing.type: Easing.OutBack; easing.overshoot: 1.25 }

    // brillo violeta del borde mientras Auraxia piensa
    Item { id: brillo; property real v: 0
        SequentialAnimation on v { running: raiz.vista === "ia"; loops: Animation.Infinite
            NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0; duration: 900; easing.type: Easing.InOutSine } } }

    // sombra suave debajo de la cápsula (flota sobre el escritorio)
    RectangularShadow {
        anchors.fill: pastilla
        radius: pastilla.radius
        offset.y: 4
        blur: 18
        spread: 0
        color: Qt.rgba(0, 0, 0, 0.32)
        // dentro de la barra, casi sin sombra; abierta, flota con su sombra
        opacity: pastilla.opacity * (pastilla.height > 40 ? 1 : 0.25)
        scale: pastilla.scale
    }

    Rectangle {
        id: pastilla
        y: 2          // centrada en la barra de arriba (28 px)
        x: (parent.width - width) / 2
        width: raiz.t[0]; height: raiz.t[1]; radius: raiz.t[2]
        color: "#000000"
        border.width: vista === "ia" ? 1.5 : 1
        border.color: vista === "ia" ? Qt.rgba(0.66, 0.55, 1, 0.45 + 0.5 * brillo.v) : Qt.rgba(1, 1, 1, 0.14)
        clip: true
        opacity: raiz.oculta ? 0 : 1
        scale: zonaRaton.hovered && vista !== "musicaGrande" ? 1.04 : 1
        Behavior on width { Muelle {} }
        Behavior on height { Muelle {} }
        Behavior on radius { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: raiz.oculta ? 380 : 160; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        // Zona que recibe el ratón: al cambiar, se agranda al momento a lo que va a ocupar
        // y se ajusta al tamaño final cuando acaba la animación.
        function ponerZona(w, h) {
            if (raiz.oculta) { isla.zona(0, 0, 1, 1); return }      // escondida: no estorba al ratón
            isla.zona((raiz.width - w) / 2 - 5, 0, w + 10, h + pastilla.y + 8)
        }
        Connections {
            target: raiz
            function onVistaChanged() {
                pastilla.ponerZona(Math.max(pastilla.width, raiz.t[0]), Math.max(pastilla.height, raiz.t[1]))
                zonaFinal.restart()
            }
        }
        Timer { id: zonaFinal; interval: 650; onTriggered: pastilla.ponerZona(raiz.t[0], raiz.t[1]) }
        Component.onCompleted: zonaFinal.start()

        HoverHandler { id: zonaRaton }
        TapHandler {
            onTapped: {
                if (vista === "reposo" || vista === "reposoEncima") isla.accion("abrir-auraxia")
                else if (vista === "descargaLista") isla.accion("abrir-descarga")
                else if (vista === "iaLista" || vista === "ia") isla.accion("abrir-auraxia")
                else if (vista === "aviso") isla.accion("cerrar")
                else if (vista === "musica") raiz.abierta = true
            }
        }

        // ---------- capas de contenido (aparecen con fundido y un poco de zoom)
        component Capa: Item {
            property string nombre
            anchors.fill: parent
            visible: opacity > 0
            opacity: raiz.capa === nombre ? 1 : 0
            scale: raiz.capa === nombre ? 1 : 0.92
            Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutBack } }
        }
        component Texto: Text {
            color: "white"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
            elide: Text.ElideRight; maximumLineCount: 1
        }
        component Portada: Rectangle {
            property real lado: 17
            width: lado; height: lado; radius: lado * 0.28; clip: true
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0; color: "#e9a26b" }
                GradientStop { position: 0.5; color: "#8b5cff" }
                GradientStop { position: 1; color: "#2a1660" }
            }
            Image {
                anchors.fill: parent; fillMode: Image.PreserveAspectCrop
                source: isla.musica.arte || ""; asynchronous: true; smooth: true
                sourceSize.width: 128; sourceSize.height: 128
            }
        }
        component Ondas: Row {
            property real alto: 13
            property int barras: 5
            spacing: 2.5
            Repeater {
                model: barras
                Rectangle {
                    width: 3; radius: 1.5; color: "#c9b8ff"
                    anchors.verticalCenter: parent.verticalCenter
                    property real f: 0.3
                    height: Math.max(3, alto * f)
                    SequentialAnimation on f {
                        running: !!isla.musica.sonando; loops: Animation.Infinite
                        NumberAnimation { to: 1; duration: 320 + index * 90; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.22; duration: 380 + (index % 3) * 110; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
        component Icono: Shape {
            // iconos dibujados (no dependen del tema de iconos)
            property string que
            property color tinta: "white"
            property real lado: 16
            width: lado; height: lado
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: que === "play" || que === "pausa" || que === "sig" || que === "ant" || que === "rayo" ? "transparent" : tinta
                fillColor: que === "play" || que === "pausa" || que === "sig" || que === "ant" || que === "rayo" || que === "volumen" ? tinta : "transparent"
                strokeWidth: 2; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                scale: Qt.size(lado / 24, lado / 24)
                PathSvg { path: ({
                    "play":    "M7 5 L19 12 L7 19 Z",
                    "pausa":   "M6.5 5 h3.5 v14 h-3.5 Z M14 5 h3.5 v14 h-3.5 Z",
                    "sig":     "M4 6 L12 12 L4 18 Z M12 6 L20 12 L12 18 Z",
                    "ant":     "M20 6 L12 12 L20 18 Z M12 6 L4 12 L12 18 Z",
                    "volumen": "M4 9.5 h3.5 L12 6 v12 L7.5 14.5 H4 Z",
                    "bajar":   "M12 4 v12 M7 11 l5 5 l5 -5 M5 20 h14",
                    "ok":      "M5 12.5 l4.5 4.5 L19 7.5",
                    "ondasVol": "M15.5 9 a4.5 4.5 0 0 1 0 6 M18 6.5 a8 8 0 0 1 0 11",
                    "alerta":  "M12 7 v6 M12 17 v0.5",
                    "rayo":    "M13 2 L4 14 h7 l-1 8 l9 -12 h-7 Z"
                })[que] || "" }
            }
        }

        // brillo de cristal arriba (da volumen a la cápsula, como el iPhone)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        // reposo: la mariposa de Auraxia, discreta
        Capa { nombre: "reposo"
            Image {
                anchors.centerIn: parent
                source: "mariposa.png"; width: 15; height: 15; smooth: true; mipmap: true
                opacity: 0.9
            }
        }
        // reposo con el ratón encima: acceso rápido a Auraxia
        Capa { nombre: "reposoEncima"
            Row {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 16; spacing: 8
                Image { source: "mariposa.png"; width: 16; height: 16; smooth: true; mipmap: true; anchors.verticalCenter: parent.verticalCenter }
                Texto { id: preg; anchors.verticalCenter: parent.verticalCenter; text: "Pregúntale a Auraxia" }
                Item { width: parent.width - 16 - preg.implicitWidth - atajo.implicitWidth - 16 - 1; height: 1 }
                Texto { id: atajo; anchors.verticalCenter: parent.verticalCenter; text: "Super+Espacio"; color: "#a9a9c8"; font.pixelSize: 12 }
            }
        }

        Capa { nombre: "musica"
            Row {
                anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 12; spacing: 9
                Portada { lado: 17; anchors.verticalCenter: parent.verticalCenter }
                Texto { width: parent.width - 17 - ondasP.width - 18; anchors.verticalCenter: parent.verticalCenter
                    text: isla.musica.titulo || ""; opacity: 0.88 }
                Ondas { id: ondasP; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        Capa { nombre: "musicaGrande"
            Item {
                anchors.fill: parent; anchors.margins: 18; anchors.leftMargin: 22; anchors.rightMargin: 22
                Row {
                    id: cabecera; width: parent.width; spacing: 16
                    Portada { lado: 66 }
                    Column {
                        width: parent.width - 66 - 16 - ondasG.width - 16
                        anchors.verticalCenter: parent.verticalCenter; spacing: 3
                        Texto { width: parent.width; text: isla.musica.titulo || ""; font.pixelSize: 16; font.weight: Font.DemiBold }
                        Texto { width: parent.width; text: isla.musica.artista || ""; font.pixelSize: 14; color: "#a9a9c8"; font.weight: Font.Normal }
                    }
                    Ondas { id: ondasG; alto: 24; barras: 6; anchors.verticalCenter: parent.verticalCenter }
                }
                // progreso
                Row {
                    id: progreso; anchors.top: cabecera.bottom; anchors.topMargin: 14; width: parent.width; spacing: 10
                    property int pos: 0
                    property int dur: isla.musica.duracion || 0
                    function mmss(s) { s = Math.max(0, s); return Math.floor(s / 60) + ":" + ("0" + (s % 60)).slice(-2) }
                    Timer { interval: 1000; repeat: true; triggeredOnStart: true
                        running: raiz.vista === "musicaGrande"
                        onTriggered: progreso.pos = isla.posicion() }
                    Texto { text: progreso.mmss(progreso.pos); font.pixelSize: 11; color: "#8c8cab"; anchors.verticalCenter: parent.verticalCenter }
                    Rectangle {
                        width: parent.width - 80; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.18)
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle { height: parent.height; radius: 2.5; color: "white"
                            width: progreso.dur > 0 ? parent.width * Math.min(1, progreso.pos / progreso.dur) : 0
                            Behavior on width { NumberAnimation { duration: 900 } } }
                    }
                    Texto { text: progreso.dur > 0 ? "-" + progreso.mmss(progreso.dur - progreso.pos) : ""; font.pixelSize: 11; color: "#8c8cab"; anchors.verticalCenter: parent.verticalCenter }
                }
                Row {
                    anchors.top: progreso.bottom; anchors.topMargin: 8; anchors.horizontalCenter: parent.horizontalCenter; spacing: 38
                    component Boton: Item {
                        property string icono; property string orden; property real lado: 22
                        width: lado + 12; height: lado + 12
                        Icono { anchors.centerIn: parent; que: parent.icono; lado: parent.lado
                            scale: pulsa.pressed ? 0.82 : (sobre.hovered ? 1.12 : 1)
                            Behavior on scale { NumberAnimation { duration: 140 } } }
                        HoverHandler { id: sobre }
                        TapHandler { id: pulsa; onTapped: isla.accion(parent.orden) }
                    }
                    Boton { icono: "ant"; orden: "previous" }
                    Boton { icono: isla.musica.sonando ? "pausa" : "play"; orden: "play-pause"; lado: 26 }
                    Boton { icono: "sig"; orden: "next" }
                }
            }
        }

        Capa { nombre: "aviso"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 18; spacing: 13
                Rectangle {
                    width: 42; height: 42; radius: 12; anchors.verticalCenter: parent.verticalCenter
                    color: isla.aviso.color || "#8b5cff"
                    Icono { anchors.centerIn: parent; lado: 22
                        que: isla.aviso.icono === "ok" ? "ok" : isla.aviso.icono === "alerta" ? "alerta" : "rayo" }
                }
                Column {
                    width: parent.width - 55; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Texto { width: parent.width; text: isla.aviso.titulo || ""; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Texto { width: parent.width; text: isla.aviso.texto || ""; font.pixelSize: 13; color: "#c5c5df"; font.weight: Font.Normal }
                }
            }
        }

        Capa { nombre: "volumen"
            Row {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                Item { width: 15; height: 15; anchors.verticalCenter: parent.verticalCenter
                    opacity: isla.volumen.silencio ? 0.4 : 1
                    Icono { que: "volumen"; lado: 15 }
                    Icono { que: "ondasVol"; lado: 15; visible: !isla.volumen.silencio } }
                Rectangle {
                    width: parent.width - 15 - 38 - 20; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.2)
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle { height: parent.height; radius: 2.5; color: isla.volumen.silencio ? "#6b6b85" : "white"
                        width: parent.width * Math.min(1, (isla.volumen.valor || 0) / 100)
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
                }
                Texto { width: 28; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                    text: isla.volumen.silencio ? "—" : (isla.volumen.valor || 0) }
            }
        }

        Capa { nombre: "descarga"
            Row {
                anchors.fill: parent; anchors.leftMargin: 11; anchors.rightMargin: 6; spacing: 9
                Icono { que: "bajar"; lado: 14; tinta: "#7dd3fc"; anchors.verticalCenter: parent.verticalCenter }
                Texto { width: parent.width - 14 - 18 - 18 - tamD.width - 9
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Descargando " + (isla.descarga.nombre || "") }
                Texto { id: tamD; text: isla.descarga.tam || ""; color: "#8c8cab"; anchors.verticalCenter: parent.verticalCenter }
                // anillo que gira (los navegadores no dicen cuánto falta)
                Shape {
                    width: 18; height: 18; anchors.verticalCenter: parent.verticalCenter
                    preferredRendererType: Shape.CurveRenderer
                    RotationAnimation on rotation { running: raiz.vista === "descarga"; from: 0; to: 360; duration: 1100; loops: Animation.Infinite }
                    ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.2); strokeWidth: 2.6; fillColor: "transparent"
                        PathAngleArc { centerX: 9; centerY: 9; radiusX: 7.5; radiusY: 7.5; startAngle: 0; sweepAngle: 360 } }
                    ShapePath { strokeColor: "#7dd3fc"; strokeWidth: 2.6; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 9; centerY: 9; radiusX: 7.5; radiusY: 7.5; startAngle: -90; sweepAngle: 110 } }
                }
            }
        }

        Capa { nombre: "descargaLista"
            Row {
                anchors.fill: parent; anchors.leftMargin: 11; anchors.rightMargin: 12; spacing: 9
                Rectangle { width: 16; height: 16; radius: 8; color: "#34d399"; anchors.verticalCenter: parent.verticalCenter
                    Icono { anchors.centerIn: parent; que: "ok"; lado: 11; tinta: "#04120c" } }
                Texto { width: parent.width - 16 - 9 - 9 - abrirT.width; anchors.verticalCenter: parent.verticalCenter
                    text: "Descarga completa" }
                Texto { id: abrirT; text: "Abrir"; color: "#a9a9c8"; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        Capa { nombre: "ia"
            Row {
                anchors.fill: parent; anchors.leftMargin: 7; anchors.rightMargin: 12; spacing: 9
                Image { source: "mariposa.png"; width: 17; height: 17; smooth: true; mipmap: true
                    anchors.verticalCenter: parent.verticalCenter; fillMode: Image.PreserveAspectFit }
                Item {
                    width: parent.width - 17 - 9 - 9 - puntos.width; height: parent.height
                    Texto { id: pensandoT; anchors.verticalCenter: parent.verticalCenter; width: parent.width
                        text: "Auraxia está pensando…"; color: "#9a9ac0"
                        SequentialAnimation on color { running: raiz.vista === "ia"; loops: Animation.Infinite
                            ColorAnimation { to: "#ffffff"; duration: 800; easing.type: Easing.InOutSine }
                            ColorAnimation { to: "#9a9ac0"; duration: 800; easing.type: Easing.InOutSine } } }
                    clip: true
                }
                Row { id: puntos; spacing: 3; anchors.verticalCenter: parent.verticalCenter
                    Repeater { model: 3
                        Rectangle { width: 4; height: 4; radius: 2; color: "#c9b8ff"
                            SequentialAnimation on opacity { running: raiz.vista === "ia"; loops: Animation.Infinite
                                PauseAnimation { duration: index * 150 }
                                NumberAnimation { to: 1; duration: 300 }
                                NumberAnimation { to: 0.25; duration: 300 }
                                PauseAnimation { duration: 300 - index * 150 } } } } }
            }
        }

        Capa { nombre: "iaLista"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 18; spacing: 13
                Image { source: "mariposa.png"; width: 36; height: 36; smooth: true; mipmap: true
                    anchors.verticalCenter: parent.verticalCenter; fillMode: Image.PreserveAspectFit }
                Column {
                    width: parent.width - 49; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Texto { width: parent.width; text: "Auraxia"; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Texto { width: parent.width; text: isla.ia.texto || "Respuesta lista. Pulsa para verla."; font.pixelSize: 13; color: "#c5c5df"; font.weight: Font.Normal }
                }
            }
        }
    }
}
