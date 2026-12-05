import QtQuick
import QtQuick.Effects
import Aurora

// Burbuja de traducción: cristal junto al ratón, con la traducción y sus botones.
// Toda la pantalla es transparente; un clic fuera de la burbuja o Esc la cierra.
Item {
    id: raiz
    focus: true
    Binding { target: Estilo; property: "oscuro"; value: burbuja.oscuro }
    readonly property bool o: burbuja.oscuro
    readonly property color tx: o ? "#F3F2FB" : "#16152B"
    readonly property color suave: o ? Qt.rgba(0.92, 0.91, 1, 0.62) : Qt.rgba(0.09, 0.08, 0.17, 0.6)
    property bool colocada: burbuja.px >= 0
    property bool saliendo: false

    Keys.onEscapePressed: burbuja.accion("cerrar")
    Keys.onPressed: (e) => {
        if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_C) { burbuja.accion("copiar"); e.accepted = true }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            burbuja.accion(burbuja.escritura ? "reemplazar" : "copiar"); e.accepted = true }
    }

    // Wayland: la posición del ratón llega al entrar en la capa. Si no llega, debajo de la isla.
    HoverHandler { id: raton; onPointChanged: if (point.position.x > 0 || point.position.y > 0) burbuja.colocar(point.position.x, point.position.y) }
    Timer { interval: 260; running: !raiz.colocada; onTriggered: burbuja.colocar(raiz.width / 2, 20) }
    TapHandler { onTapped: (p) => { if (!tarjeta.contains(tarjeta.mapFromItem(raiz, p.position))) burbuja.accion("cerrar") } }

    // ancho según lo largo del texto (como mucho 640)
    readonly property real ancho: Math.min(640, Math.max(380, medida.width + 40))
    TextMetrics { id: medida; font.family: "Inter"; font.pixelSize: 16; text: (burbuja.traduccion || burbuja.original).slice(0, 90) }

    Rectangle {      // sombra suave
        anchors.fill: tarjeta; anchors.topMargin: 10; anchors.margins: -2
        radius: tarjeta.radius + 4; color: "transparent"; opacity: tarjeta.opacity
        layer.enabled: true
        layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 40; shadowEnabled: false }
        Rectangle { anchors.fill: parent; anchors.margins: 14; radius: parent.radius; color: raiz.o ? "#80000000" : "#33141a50" }
    }

    Rectangle {
        id: tarjeta
        width: raiz.ancho
        height: col.implicitHeight + 30
        radius: 20
        // junto al ratón: debajo si cabe; si no, encima. Sin salirse de la pantalla.
        readonly property real bx: Math.max(12, Math.min(raiz.width - width - 12, burbuja.px - 60))
        readonly property bool arriba: burbuja.py + 22 + height > raiz.height - 12
        x: bx
        y: Math.max(40, arriba ? burbuja.py - height - 16 : burbuja.py + 22)
        color: raiz.o ? Qt.rgba(0.11, 0.1, 0.18, 0.86) : Qt.rgba(1, 1, 1, 0.84)
        border.width: 1
        border.color: raiz.o ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.7)
        opacity: raiz.colocada && !raiz.saliendo ? 1 : 0
        scale: raiz.colocada ? 1 : 0.96
        transformOrigin: arriba ? Item.Bottom : Item.Top
        Behavior on opacity { NumberAnimation { duration: Estilo.normal; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Estilo.lenta; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
        Behavior on height { NumberAnimation { duration: Estilo.normal; easing.type: Easing.OutCubic } }
        Rectangle {    // línea de luz arriba
            x: 18; y: 1; width: parent.width - 36; height: 1
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: raiz.o ? Qt.rgba(1, 1, 1, 0.16) : "white" }
                GradientStop { position: 1; color: "transparent" } }
        }

        Column {
            id: col
            x: 18; y: 15; width: parent.width - 36; spacing: 10
            Row {
                width: parent.width; spacing: 9
                Image { source: "mariposa.svg"; width: 16; height: 16; sourceSize: Qt.size(64, 64); smooth: true
                    anchors.verticalCenter: parent.verticalCenter }
                Text { text: burbuja.estado === "vacia" ? "Traducir" : burbuja.titulo; color: raiz.suave
                    font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter }
                Item { width: parent.width - 16 - 9 * 3 - tituloAncho.width - tecla.width; height: 1
                    TextMetrics { id: tituloAncho; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
                        text: burbuja.estado === "vacia" ? "Traducir" : burbuja.titulo } }
                Rectangle { id: tecla; width: tt.implicitWidth + 12; height: 19; radius: 6
                    color: raiz.o ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.06)
                    anchors.verticalCenter: parent.verticalCenter
                    Text { id: tt; anchors.centerIn: parent; text: "Super T"; color: raiz.suave
                        font.family: "JetBrains Mono"; font.pixelSize: 11; font.weight: Font.DemiBold } }
            }
            // la traducción (o «traduciendo…» con unos puntos)
            Text {
                width: parent.width
                visible: burbuja.estado === "lista"
                text: burbuja.traduccion
                color: raiz.tx; wrapMode: Text.Wrap
                font.family: "Inter"; font.pixelSize: 16; font.weight: Font.Medium; lineHeight: 1.18
                maximumLineCount: 14; elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            Row {
                visible: burbuja.estado === "traduciendo"
                spacing: 10; height: 30
                AnilloPuntos { lado: 16; tinta: Estilo.acento; activo: burbuja.estado === "traduciendo"
                    anchors.verticalCenter: parent.verticalCenter }
                Text { text: "Traduciendo…"; color: raiz.suave; font.family: "Inter"; font.pixelSize: 15
                    anchors.verticalCenter: parent.verticalCenter }
            }
            Text {
                width: parent.width
                visible: burbuja.estado === "vacia" || burbuja.estado === "sinMotor"
                text: burbuja.estado === "vacia" ? "Selecciona un texto con el ratón y pulsa Super + T."
                    : "No he podido traducirlo: faltan los modelos de traducción y la IA local no responde."
                color: raiz.tx; wrapMode: Text.Wrap; font.family: "Inter"; font.pixelSize: 15
            }
            Text {
                visible: burbuja.conIa && burbuja.estado === "lista"
                text: "Traducido con la IA de tu PC"
                color: raiz.suave; font.family: "Inter"; font.pixelSize: 12
            }
            Item {
                visible: burbuja.estado === "lista"
                width: parent.width; height: 30
                Row {
                    spacing: 8
                    Boton { texto: burbuja.escritura ? "Reemplazar" : "Copiar"; icono: burbuja.escritura ? "cambiar" : "copiar"; principal: true
                        onPulsado: burbuja.accion(burbuja.escritura ? "reemplazar" : "copiar") }
                    Boton { visible: burbuja.escritura; texto: "Copiar"; icono: "copiar"; onPulsado: burbuja.accion("copiar") }
                    Boton { visible: !burbuja.escritura && burbuja.puedeEscuchar && burbuja.destinoNombre === "Español"
                        texto: "Escuchar"; icono: "altavoz"; onPulsado: burbuja.accion("escuchar") }
                    Boton { visible: !burbuja.escritura; texto: "Explicar con Auraxia"; icono: "bombilla"; onPulsado: burbuja.accion("explicar") }
                }
                Boton { anchors.right: parent.right; visible: burbuja.variosDestinos; texto: burbuja.destinoNombre + " ▾"; icono: "globo"
                    onPulsado: burbuja.accion("cambiar") }
            }
        }
    }

    component Boton: Rectangle {
        id: b
        property string texto
        property string icono
        property bool principal: false
        signal pulsado()
        height: 30; radius: 10
        width: fila.implicitWidth + 24
        color: principal ? Estilo.acento
             : sobre.hovered ? (raiz.o ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.1))
             : (raiz.o ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.06))
        scale: toque.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: Estilo.rapida } }
        Behavior on color { ColorAnimation { duration: Estilo.rapida } }
        Row {
            id: fila; anchors.centerIn: parent; spacing: 6
            Icono { que: b.icono; tinta: b.principal ? "white" : raiz.tx; anchors.verticalCenter: parent.verticalCenter }
            Text { text: b.texto; color: b.principal ? "white" : raiz.tx; font.family: "Inter"; font.pixelSize: 13
                font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
        }
        HoverHandler { id: sobre; cursorShape: Qt.PointingHandCursor }
        TapHandler { id: toque; onTapped: b.pulsado() }
    }
}
