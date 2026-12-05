import QtQuick
import Aurora

// Barra de subtítulos: cristal oscuro abajo en el centro (encima del dock), con lo que se dice
// en pequeño y la traducción en grande. Debajo, una pastilla con los controles (sale al pasar
// el ratón). Se arrastra por el asa (⋮⋮) y recuerda su sitio. Solo la barra recibe el ratón.
Item {
    id: raiz
    readonly property var tams: [19, 23, 29]
    readonly property int letra: tams[Math.max(0, Math.min(2, subs.tam))]
    readonly property bool hayTexto: subs.traduccion !== "" || subs.original !== ""
    property bool controles: true
    Timer { id: ocultar; interval: 5000; running: true; onTriggered: raiz.controles = sobre.hovered }

    // sitio: el guardado o abajo en el centro, encima del dock
    property real cx: subs.sitio[0] >= 0 ? subs.sitio[0] : width / 2
    property real by: subs.sitio[1] >= 0 ? Math.min(subs.sitio[1], height - 20) : height - 104

    Item {
        id: grupo
        width: Math.max(barra.width, mandos.width)
        height: barra.height + 10 + mandos.height
        x: Math.max(8, Math.min(raiz.width - width - 8, raiz.cx - width / 2))
        y: Math.max(8, Math.min(raiz.height - height - 8, raiz.by - height))
        onXChanged: zonaT.restart()
        onYChanged: zonaT.restart()
        onWidthChanged: zonaT.restart()
        onHeightChanged: zonaT.restart()
        HoverHandler { id: sobre; onHoveredChanged: if (hovered) { raiz.controles = true; ocultar.stop() } else ocultar.restart() }

        Rectangle {
            id: barra
            anchors.horizontalCenter: parent.horizontalCenter
            width: raiz.hayTexto ? Math.min(raiz.width * 0.62, Math.max(420, Math.max(med.width, medO.width) + 48)) : espera.implicitWidth + 36
            height: raiz.hayTexto ? textos.implicitHeight + 26 : 40
            radius: raiz.hayTexto ? 18 : 20
            color: Qt.rgba(0, 0, 0, 0.72)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.1)
            Behavior on width { NumberAnimation { duration: Estilo.lenta; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: Estilo.normal; easing.type: Easing.OutCubic } }
            TextMetrics { id: med; font.family: "Inter"; font.pixelSize: raiz.letra; font.weight: Font.DemiBold; text: subs.traduccion || subs.original }
            TextMetrics { id: medO; font.family: "Inter"; font.pixelSize: Math.round(raiz.letra * 0.62); text: subs.conOriginal && subs.traduccion ? subs.original : "" }

            Column {
                id: textos
                visible: raiz.hayTexto
                anchors.centerIn: parent
                width: parent.width - 44
                spacing: 4
                Text {      // lo que se dice, en su idioma (pequeño y suave)
                    width: parent.width
                    visible: subs.conOriginal && subs.traduccion !== "" && subs.original !== ""
                    text: subs.original
                    color: Qt.rgba(1, 1, 1, 0.55); font.family: "Inter"; font.pixelSize: Math.round(raiz.letra * 0.62)
                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideLeft
                }
                Text {      // la traducción (o lo que se dice, si ya está en español)
                    width: parent.width
                    text: subs.traduccion || subs.original
                    color: "white"; font.family: "Inter"; font.pixelSize: raiz.letra; font.weight: Font.DemiBold
                    lineHeight: 1.12
                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideLeft
                }
            }
            Row {
                id: espera
                visible: !raiz.hayTexto
                anchors.centerIn: parent; spacing: 9
                Icono { que: "cc"; lado: 17; tinta: "white"; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: subs.estado === "cargando" ? "Preparando los subtítulos…"
                        : subs.estado === "error" ? subs.mensaje
                        : "Subtítulos puestos · esperando que alguien hable"
                    color: Qt.rgba(1, 1, 1, 0.78); font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Medium
                }
            }
        }

        // pastilla de controles (cristal), debajo de la barra
        Rectangle {
            id: mandos
            anchors.horizontalCenter: parent.horizontalCenter
            y: barra.height + 10
            width: filaM.implicitWidth + 12; height: 42; radius: 16
            color: Qt.rgba(0.11, 0.1, 0.18, 0.82)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12)
            opacity: raiz.controles ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Estilo.lenta } }
            Row {
                id: filaM
                anchors.centerIn: parent; spacing: 6
                Rectangle {     // asa para arrastrar
                    width: 30; height: 30; radius: 10; color: "transparent"
                    Icono { anchors.centerIn: parent; que: "mover"; tinta: Qt.rgba(1, 1, 1, 0.6); grosor: 2.6 }
                    DragHandler {
                        id: arrastre
                        target: null
                        property real x0; property real y0
                        onActiveChanged: {
                            if (active) { x0 = raiz.cx; y0 = raiz.by }
                            else subs.guardarSitio(Math.round(raiz.cx), Math.round(raiz.by))
                        }
                        onTranslationChanged: if (active) { raiz.cx = x0 + translation.x; raiz.by = y0 + translation.y }
                    }
                    HoverHandler { cursorShape: arrastre.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
                }
                Boton { icono: "globo"; texto: subs.idiomasLargo; onPulsado: subs.accion("idioma") }
                Boton { texto: "Original arriba"; icono: subs.conOriginal ? "ok" : ""; visible: subs.traduce
                    onPulsado: subs.accion("original") }
                Boton { icono: "tam"; texto: "Tamaño"; onPulsado: subs.accion("tam") }
                Boton { icono: "lista"; texto: "Ver todo lo dicho"; onPulsado: subs.accion("todo") }
                Boton { icono: "cerrar"; texto: ""; onPulsado: subs.accion("cerrar") }
            }
        }
    }
    Timer { id: zonaT; interval: 30; onTriggered: subs.zona(grupo.x, grupo.y, grupo.width, grupo.height) }
    Component.onCompleted: zonaT.start()

    component Boton: Rectangle {
        id: b
        property string texto
        property string icono
        signal pulsado()
        height: 30; radius: 10
        width: texto ? fila.implicitWidth + 22 : 30
        color: sobreB.hovered ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.1)
        scale: toque.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: Estilo.rapida } }
        Behavior on color { ColorAnimation { duration: Estilo.rapida } }
        Row {
            id: fila; anchors.centerIn: parent; spacing: 6
            Icono { visible: b.icono !== ""; que: b.icono; tinta: "white"; anchors.verticalCenter: parent.verticalCenter }
            Text { visible: b.texto !== ""; text: b.texto; color: "white"; font.family: "Inter"; font.pixelSize: 13
                font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
        }
        HoverHandler { id: sobreB; cursorShape: Qt.PointingHandCursor }
        TapHandler { id: toque; onTapped: b.pulsado() }
    }
}
