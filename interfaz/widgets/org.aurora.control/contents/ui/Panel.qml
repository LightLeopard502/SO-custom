import QtQuick
import QtQuick.Effects

// Centro de control de Aurora (lo de dentro de la ventanita). Solo usa QtQuick, así se puede
// probar fuera de Plasma. main.qml le pasa los datos (aurora-control estado) y recoge las acciones.
Item {
    id: panel
    property var datos: ({})
    property bool oscuro: false
    property color acento: "#8B5CFF"
    property var ocultos: []          // controles que el usuario ha quitado
    property bool editando: false
    signal accion(string que, var valor)
    signal cambiarOcultos(var lista)

    readonly property color cTexto: oscuro ? "#F2F2FA" : "#1D1D2B"
    readonly property color cSuave: oscuro ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.50)
    readonly property color cTeja: oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.62)
    readonly property color cBordeTeja: oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.05)
    readonly property color cApagado: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.07)

    readonly property int u: 72        // una casilla
    readonly property int g: 10        // hueco entre casillas
    readonly property int ancho: 4 * u + 3 * g
    implicitWidth: ancho + 28
    implicitHeight: columna.implicitHeight + 28

    function visible_(id) { return editando || ocultos.indexOf(id) < 0 }
    function alternarOculto(id) {
        var l = ocultos.slice()
        var i = l.indexOf(id)
        if (i >= 0) l.splice(i, 1); else l.push(id)
        cambiarOcultos(l)
    }
    readonly property var d: datos || ({})
    readonly property var red: d.red || ({})
    readonly property var bt: d.bt || ({})
    readonly property var musica: d.musica || ({})

    // ---------- piezas ----------
    component Icono: Image {
        property string nombre
        property bool blanco: panel.oscuro
        width: 18; height: 18
        sourceSize: Qt.size(width * 2, height * 2); mipmap: true
        source: Qt.resolvedUrl("../iconos/" + nombre + (blanco ? "" : "-n") + ".svg")
        smooth: true
    }

    // Casilla de cristal. «ident» sirve para quitarla/ponerla en modo edición.
    component Teja: Rectangle {
        id: teja
        property string ident
        property int columnas: 1
        property int filas: 1
        default property alias contenido: dentro.data
        readonly property bool oculta: panel.ocultos.indexOf(ident) >= 0
        visible: panel.visible_(ident)
        width: columnas * panel.u + (columnas - 1) * panel.g
        height: filas * panel.u + (filas - 1) * panel.g
        radius: filas === 1 && columnas === 1 ? 20 : 22
        color: panel.cTeja; border.color: panel.cBordeTeja
        opacity: panel.editando && oculta ? 0.4 : 1
        scale: panel.editando ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Item { id: dentro; anchors.fill: parent; enabled: !panel.editando }
        Rectangle {    // − / + en modo edición
            visible: panel.editando
            x: -5; y: -5; width: 22; height: 22; radius: 11
            color: teja.oculta ? "#34C759" : (panel.oscuro ? "#5A5A6A" : "#8E8E9A")
            border.color: panel.oscuro ? "#2A2A36" : "white"; border.width: 1.5
            Icono { anchors.centerIn: parent; width: 14; height: 14; blanco: true; nombre: teja.oculta ? "mas" : "menos" }
            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: panel.alternarOculto(teja.ident) }
        }
    }

    // Botón redondo de encender/apagar (como los del Mac)
    component Interruptor: Rectangle {
        id: bi
        property bool activo: false
        property string icono
        signal pulsado()
        width: 34; height: 34; radius: 17
        color: activo ? panel.acento : panel.cApagado
        Behavior on color { ColorAnimation { duration: 180 } }
        Icono { anchors.centerIn: parent; nombre: bi.icono; blanco: bi.activo || panel.oscuro }
        // al cambiar, un pequeño rebote (como el «Switch» del vídeo de referencia)
        property real rebote: 1
        property bool listo: false
        Component.onCompleted: listo = true
        onActivoChanged: if (listo) { animRebote.restart(); animVidrio.restart() }
        SequentialAnimation { id: animRebote
            NumberAnimation { target: bi; property: "rebote"; to: 1.12; duration: 140; easing.type: Easing.OutQuad }
            NumberAnimation { target: bi; property: "rebote"; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2 }
        }
        property real hundido: zi.pressed ? 0.9 : 1
        Behavior on hundido { NumberAnimation { duration: 110 } }
        scale: hundido * rebote
        // cristal líquido (4-dic): al cambiar, el botón se vuelve un instante una burbuja de cristal
        property real vidrio: 0
        SequentialAnimation { id: animVidrio
            NumberAnimation { target: bi; property: "vidrio"; to: 1; duration: 120; easing.type: Easing.OutQuad }
            NumberAnimation { target: bi; property: "vidrio"; to: 0; duration: 300; easing.type: Easing.InOutQuad }
        }
        Rectangle {
            visible: bi.vidrio > 0.01
            anchors.centerIn: parent; width: parent.width * (1 + 0.22 * bi.vidrio); height: width; radius: width / 2
            color: Qt.rgba(1, 1, 1, 0.16 * bi.vidrio)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.85 * bi.vidrio)
            Rectangle {
                x: parent.width * 0.24; width: parent.width * 0.52; y: 2; height: parent.height * 0.3; radius: height / 2
                opacity: bi.vidrio
                gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.7) } GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) } }
            }
        }
        MouseArea { id: zi; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bi.pulsado() }
    }

    // Deslizador gordo con el icono dentro (volumen, brillo)
    component Deslizador: Item {
        id: sl
        property real valor: 0          // 0..100 (lo que llega del sistema)
        property string icono
        property string iconoCero: icono
        property bool altavoz: false     // icono de sonido animado (las ondas se apagan al silenciar)
        property bool mudo: false
        signal mover(int v)
        signal soltar(int v)
        property real local: valor
        property bool arrastrando: false
        onValorChanged: if (!arrastrando && !espera.running) local = valor
        height: 30
        Rectangle {
            id: pista
            anchors.fill: parent; radius: height / 2
            color: panel.cApagado; clip: true
            Rectangle {
                width: Math.max(pista.height, pista.width * sl.local / 100); height: parent.height; radius: height / 2
                color: panel.oscuro ? "#F2F2FA" : "white"
                border.color: panel.oscuro ? "transparent" : Qt.rgba(0, 0, 0, 0.06)
                Behavior on width { enabled: !sl.arrastrando; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
            Icono {
                x: 8; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16
                visible: !sl.altavoz
                nombre: sl.local <= 0 ? sl.iconoCero : sl.icono; blanco: false
                opacity: 0.75
            }
            Altavoz {
                x: 8; anchors.verticalCenter: parent.verticalCenter; lado: 16; grosor: 2
                visible: sl.altavoz; tinta: "#1d1d2b"; opacity: 0.75
                mudo: sl.mudo || sl.local <= 0; nivel: sl.local
            }
        }
        // Lupa de cristal: aparece en el borde del relleno mientras arrastras
        property real lupa: 0
        Behavior on lupa { NumberAnimation { duration: sl.arrastrando ? 180 : 320; easing.type: sl.arrastrando ? Easing.OutQuad : Easing.OutBack } }
        Item {
            id: lente
            readonly property real fin: Math.max(pista.height, pista.width * sl.local / 100)
            readonly property bool sinGrafica: GraphicsInfo.api === GraphicsInfo.Software
            readonly property real aumento: 1.5
            visible: sl.lupa > 0.01
            width: 70 * (0.6 + 0.4 * sl.lupa); height: 44 * (0.6 + 0.4 * sl.lupa)
            x: Math.max(0, Math.min(sl.width - width, fin - width / 2 - 4))
            anchors.verticalCenter: parent.verticalCenter
            opacity: Math.min(1, sl.lupa * 1.4)
            // sombra suave solo por fuera (por dentro se ve lo de debajo)
            MultiEffect {
                anchors.fill: parent; visible: !lente.sinGrafica
                source: formaLente; shadowEnabled: true; shadowColor: Qt.rgba(0, 0, 0, 0.35); shadowBlur: 0.5
                shadowVerticalOffset: 3; maskEnabled: true; maskSource: formaLente; maskInverted: true
                maskThresholdMin: 0.5; maskSpreadAtMin: 0.5
            }
            // lo que hay debajo, aumentado (como una lupa de verdad), recortado con la forma de la lente
            Item {
                id: aumentado
                anchors.fill: parent; visible: false; layer.enabled: !lente.sinGrafica
                ShaderEffectSource {
                    sourceItem: pista; live: true; hideSource: false
                    width: pista.width * lente.aumento; height: pista.height * lente.aumento
                    x: lente.width / 2 - (lente.x + lente.width / 2) * lente.aumento
                    y: (lente.height - height) / 2
                }
            }
            Rectangle { id: formaLente; anchors.fill: parent; radius: height / 2; visible: false; layer.enabled: !lente.sinGrafica }
            MultiEffect {
                anchors.fill: parent; visible: !lente.sinGrafica
                source: aumentado; maskEnabled: true; maskSource: formaLente; autoPaddingEnabled: false
                maskThresholdMin: 0.5; maskSpreadAtMin: 0.5
            }
            Rectangle {   // cuerpo de cristal
                anchors.fill: parent; radius: height / 2; antialiasing: true
                color: Qt.rgba(1, 1, 1, lente.sinGrafica ? (panel.oscuro ? 0.16 : 0.32) : 0.06)
            }
            // borde que separa un poco los colores (azul a un lado, naranja al otro)
            Rectangle { anchors.fill: parent; anchors.leftMargin: -1; anchors.rightMargin: 1; radius: height / 2
                color: "transparent"; border.width: 1.6; border.color: Qt.rgba(1, 0.52, 0.2, 0.55) }
            Rectangle { anchors.fill: parent; anchors.leftMargin: 1; anchors.rightMargin: -1; radius: height / 2
                color: "transparent"; border.width: 1.6; border.color: Qt.rgba(0.24, 0.52, 1, 0.55) }
            Rectangle { anchors.fill: parent; radius: height / 2; color: "transparent"
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.95) }
            Rectangle {   // brillo arriba
                x: parent.height * 0.3; width: parent.width - 2 * x; y: 2; height: parent.height * 0.34
                radius: height / 2
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.75) }
                    GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
                }
            }
            Rectangle {   // reflejo abajo
                x: parent.height * 0.38; width: parent.width - 2 * x; height: 1.4; y: parent.height - 4
                radius: 1; color: Qt.rgba(1, 1, 1, 0.6)
            }
        }
        Timer { id: espera; interval: 1200 }     // tras soltar, no hacer caso a datos viejos un momento
        Timer { id: freno; interval: 90; onTriggered: sl.mover(Math.round(sl.local)) }
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            function pon(x) { sl.local = Math.max(0, Math.min(100, x / width * 100)); if (!freno.running) freno.start() }
            onPressed: (e) => { sl.arrastrando = true; sl.lupa = 1; pon(e.x) }
            onPositionChanged: (e) => pon(e.x)
            onReleased: { sl.arrastrando = false; sl.lupa = 0; espera.restart(); sl.soltar(Math.round(sl.local)) }
            onWheel: (e) => { sl.local = Math.max(0, Math.min(100, sl.local + (e.angleDelta.y > 0 ? 5 : -5))); espera.restart(); sl.soltar(Math.round(sl.local)) }
        }
    }

    // Casilla pequeña con un icono y su nombre debajo
    component Atajo: Teja {
        id: at
        property string icono
        property string nombre
        property bool activo: false
        property bool tema: false        // en vez del icono, luna/sol que se transforma
        signal pulsado()
        Column {
            anchors.centerIn: parent; spacing: 6
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 30; height: 30; radius: 15
                color: at.activo ? panel.acento : "transparent"
                Behavior on color { ColorAnimation { duration: 180 } }
                Icono { anchors.centerIn: parent; width: 20; height: 20; nombre: at.icono; blanco: at.activo || panel.oscuro; visible: !at.tema }
                IconoTema { anchors.centerIn: parent; lado: 20; visible: at.tema; sol: !at.activo
                    tinta: at.activo || panel.oscuro ? "white" : "#1d1d2b" }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: at.nombre; color: panel.cTexto; font.family: "Inter"; font.pixelSize: 10
                font.weight: Font.Medium
            }
        }
        MouseArea {
            anchors.fill: parent; enabled: !panel.editando; cursorShape: Qt.PointingHandCursor
            onClicked: at.pulsado()
        }
    }

    // ---------- distribución ----------
    Column {
        id: columna
        x: 14; y: 14; width: panel.ancho
        spacing: panel.g

        Row {
            spacing: panel.g
            visible: panel.visible_("conexiones") || panel.visible_("musica")
            // Conexiones: Wi-Fi o cable, y Bluetooth
            Teja {
                ident: "conexiones"; columnas: 2; filas: 2
                Column {
                    anchors.fill: parent; anchors.margins: 14; spacing: 12
                    Row {
                        spacing: 10
                        Interruptor {
                            icono: panel.red.tipo === "cable" ? "cable" : "wifi"
                            activo: panel.red.tipo === "cable" || panel.red.wifi === true
                            onPulsado: if (panel.red.hayWifi) panel.accion("wifi", "")
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter; width: 70
                            Text { text: panel.red.tipo === "cable" ? "Red" : "Wi-Fi"; color: panel.cTexto; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { width: parent.width; elide: Text.ElideRight
                                text: panel.red.tipo === "ninguna" ? (panel.red.wifi ? "Sin conectar" : "Apagado") : (panel.red.nombre || "")
                                color: panel.cSuave; font.family: "Inter"; font.pixelSize: 11 }
                        }
                    }
                    Row {
                        spacing: 10
                        Interruptor {
                            icono: "bluetooth"; activo: panel.bt.on === true
                            opacity: panel.bt.hay ? 1 : 0.45
                            onPulsado: if (panel.bt.hay) panel.accion("bluetooth", "")
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text { text: "Bluetooth"; color: panel.cTexto; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { text: !panel.bt.hay ? "No hay" : (panel.bt.on ? "Activado" : "Desactivado")
                                color: panel.cSuave; font.family: "Inter"; font.pixelSize: 11 }
                        }
                    }
                }
            }
            // Música que suena
            Teja {
                ident: "musica"; columnas: 2; filas: 2
                id: tejaMusica
                // se tiñe con el color de la portada de la canción (si no hay, el violeta de siempre)
                property color tinte: panel.musica.color || "#8B5CFF"
                Behavior on tinte { ColorAnimation { duration: 700; easing.type: Easing.InOutQuad } }
                Rectangle {
                    anchors.fill: parent; radius: 22
                    opacity: panel.musica.hay ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(tejaMusica.tinte.r, tejaMusica.tinte.g, tejaMusica.tinte.b, panel.oscuro ? 0.42 : 0.30) }
                        GradientStop { position: 1; color: Qt.rgba(tejaMusica.tinte.r, tejaMusica.tinte.g, tejaMusica.tinte.b, panel.oscuro ? 0.10 : 0.06) }
                    }
                }
                Column {
                    anchors.fill: parent; anchors.margins: 14; spacing: 4
                    Forma {
                        width: 40; height: 40; radio: 10
                        colores: panel.musica.hay ? (panel.musica.color ? [Qt.lighter(tejaMusica.tinte, 1.25), Qt.darker(tejaMusica.tinte, 1.25)] : ["#C56BFF", "#5B6CFF"]) : [panel.cApagado, panel.cApagado]
                        Icono { anchors.centerIn: parent; width: 20; height: 20; nombre: "musica"; blanco: panel.musica.hay || panel.oscuro }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.accion("musica", "abrir") }
                    }
                    Item { width: 1; height: 4 }
                    Text { width: parent.width; elide: Text.ElideRight
                        text: panel.musica.hay ? panel.musica.titulo : "Nada sonando"
                        color: panel.cTexto; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { width: parent.width; elide: Text.ElideRight
                        text: panel.musica.hay ? (panel.musica.artista || panel.musica.app) : "Spotify, Chrome…"
                        color: panel.cSuave; font.family: "Inter"; font.pixelSize: 11 }
                    Item { width: 1; height: 4 }
                    Row {
                        spacing: 14; opacity: panel.musica.hay ? 1 : 0.4
                        anchors.horizontalCenter: parent.horizontalCenter
                        Repeater {
                            model: [["anterior", "anterior"], ["play", "play"], ["siguiente", "siguiente"]]   // fijo: si cambiara, el play/pausa no podría animarse
                            Item {
                                required property var modelData
                                width: 22; height: 22
                                Icono { anchors.centerIn: parent; nombre: parent.modelData[0]; width: 17; height: width
                                        visible: parent.modelData[1] !== "play" }
                                PlayPausa { anchors.centerIn: parent; lado: 22; visible: parent.modelData[1] === "play"
                                        sonando: panel.musica.sonando === true; tinta: panel.oscuro ? "white" : "#1d1d2b" }
                                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                                    onClicked: panel.accion("musica", parent.modelData[1]) }
                            }
                        }
                    }
                }
            }
        }

        Row {
            spacing: panel.g
            visible: panel.visible_("nomolestar") || panel.visible_("tema") || panel.visible_("captura")
            Teja {
                id: tejaNm
                ident: "nomolestar"; columnas: 2
                Row {
                    anchors.verticalCenter: parent.verticalCenter; x: 14; spacing: 10
                    Interruptor { icono: "luna"; activo: panel.d.nm === true; onPulsado: panel.accion("no-molestar", "") }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "No molestar"; color: panel.cTexto; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Text { text: panel.d.nm ? "Activado" : "Desactivado"; color: panel.cSuave; font.family: "Inter"; font.pixelSize: 11 }
                    }
                }
            }
            Atajo { ident: "tema"; icono: "contraste"; tema: true; nombre: panel.d.oscuro ? "Oscuro" : "Claro"; activo: panel.d.oscuro === true
                onPulsado: panel.accion("tema", "") }
            Atajo { ident: "captura"; icono: "camara"; nombre: "Captura"; onPulsado: panel.accion("captura", "") }
        }

        Teja {
            ident: "brillo"; columnas: 4; height: 62
            visible: panel.visible_("brillo") && (panel.editando || (panel.d.brillo !== undefined && panel.d.brillo >= 0))
            Text { x: 14; y: 8; text: "Pantalla"; color: panel.cTexto; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
            Deslizador {
                x: 12; y: 26; width: parent.width - 24
                icono: "sol"; valor: Math.max(0, panel.d.brillo || 0)
                onMover: (v) => panel.accion("brillo", Math.max(1, v)); onSoltar: (v) => panel.accion("brillo", Math.max(1, v))
            }
        }

        Teja {
            id: tejaSonido
            ident: "sonido"; columnas: 4
            // al pulsar en «Sonido» se despliega la lista de salidas (monitor, altavoces, auriculares...)
            property bool verSalidas: false
            readonly property var salidas: panel.d.salidas || []
            readonly property var activa: { for (var i = 0; i < salidas.length; ++i) if (salidas[i].activa) return salidas[i]; return null }
            height: 62 + (verSalidas && salidas.length ? listaSalidas.height + 8 : 0)
            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            clip: true
            Row {
                x: 14; y: 8; spacing: 6
                Text { text: "Sonido"; color: panel.cTexto; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
                Text { visible: !!tejaSonido.activa; text: tejaSonido.activa ? "· " + tejaSonido.activa.nombre : ""
                       color: panel.cSuave; font.family: "Inter"; font.pixelSize: 11; anchors.baseline: parent.children[0].baseline
                       elide: Text.ElideRight; width: Math.min(implicitWidth, 190) }
                Text { visible: tejaSonido.salidas.length > 1; text: "›"; color: panel.cSuave; font.pixelSize: 14
                       rotation: tejaSonido.verSalidas ? 90 : 0; anchors.verticalCenter: parent.children[0].verticalCenter
                       Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
            }
            MouseArea {
                x: 0; y: 0; width: parent.width - 90; height: 24
                enabled: tejaSonido.salidas.length > 1
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: tejaSonido.verSalidas = !tejaSonido.verSalidas
            }
            Column {
                id: listaSalidas
                x: 8; y: 62; width: parent.width - 16
                opacity: tejaSonido.verSalidas ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Repeater {
                    model: tejaSonido.salidas
                    delegate: Rectangle {
                        width: listaSalidas.width; height: 30; radius: 9
                        color: zonaSalida.containsMouse ? panel.cApagado : "transparent"
                        Rectangle {
                            x: 8; anchors.verticalCenter: parent.verticalCenter
                            width: 14; height: 14; radius: 7
                            color: modelData.activa ? panel.acento : "transparent"
                            border.color: modelData.activa ? panel.acento : panel.cSuave; border.width: 1.5
                            Rectangle { anchors.centerIn: parent; width: 5; height: 5; radius: 2.5; color: "white"; visible: modelData.activa }
                        }
                        Text { x: 30; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 38
                               text: modelData.nombre; elide: Text.ElideRight
                               color: panel.cTexto; font.family: "Inter"; font.pixelSize: 12
                               font.weight: modelData.activa ? Font.DemiBold : Font.Normal }
                        MouseArea { id: zonaSalida; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { panel.accion("salida", modelData.id); tejaSonido.verSalidas = false } }
                    }
                }
            }
            Text { anchors.right: parent.right; anchors.rightMargin: 14; y: 8
                text: panel.d.mudo ? "Silenciado" : Math.round(panel.d.vol || 0) + " %"
                color: panel.cSuave; font.family: "Inter"; font.pixelSize: 11
                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: panel.accion("mudo", "") } }
            Deslizador {
                x: 12; y: 26; width: parent.width - 24
                icono: panel.d.mudo ? "mudo" : "altavoz"; iconoCero: "mudo"
                altavoz: true; mudo: panel.d.mudo === true
                valor: panel.d.mudo ? 0 : (panel.d.vol || 0)
                onMover: (v) => panel.accion("volumen", v); onSoltar: (v) => panel.accion("volumen", v)
            }
        }

        Row {
            spacing: panel.g
            visible: panel.visible_("aspecto") || panel.visible_("bloquear") || panel.visible_("movil") || panel.visible_("ajustes")
            Atajo { ident: "aspecto"; icono: "paleta"; nombre: "Aspecto"; onPulsado: panel.accion("abrir", "aurora-aspecto") }
            Atajo { ident: "movil"; icono: "movil"; nombre: "Mi móvil"; onPulsado: panel.accion("abrir", "aurora-movil") }
            Atajo { ident: "bloquear"; icono: "candado"; nombre: "Bloquear"; onPulsado: panel.accion("abrir", "loginctl lock-session") }
            Atajo { ident: "ajustes"; icono: "control"; nombre: "Ajustes"; onPulsado: panel.accion("abrir", "aurora-ajustes") }
        }

        // Editar: elegir qué controles salen
        Item {
            width: parent.width; height: 26
            Text {
                anchors.centerIn: parent
                text: panel.editando ? "Listo" : "Editar controles…"
                color: panel.editando ? panel.acento : panel.cSuave
                font.family: "Inter"; font.pixelSize: 12; font.weight: panel.editando ? Font.DemiBold : Font.Normal
                MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: panel.editando = !panel.editando }
            }
        }
    }
}
