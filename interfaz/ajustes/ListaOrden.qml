import QtQuick
import QtQuick.Effects
import Aurora
import "."

// Lista que se ordena arrastrando: [agarre] [icono] Nombre ........ [interruptor]
Item {
    id: l
    property var elementos: []       // [{clave, nombre, activo}] como están ahora
    property var iconos: ({})        // clave -> icono
    signal ordenar(var claves)
    signal encender(string clave, bool activo)
    readonly property int alto: 50
    width: parent ? parent.width : 400
    height: orden.length * alto

    property var orden: []           // las claves, tal como se ven (al arrastrar cambia antes de guardarse)
    readonly property string claves: elementos.map((e) => e.clave).sort().join()
    property string cogida: ""
    property bool quieta: true       // recién cambiada por ti: no hacer caso de lo leído un momento antes
    Timer { id: calma; interval: 2500; onTriggered: { l.quieta = true; l.leer() } }
    onElementosChanged: leer()
    function leer() {
        if (cogida !== "" || !quieta) return
        const o = elementos.map((e) => e.clave)
        if (o.join() !== orden.join()) orden = o
    }
    function mover(clave, a) {
        const o = orden.filter((c) => c !== clave)
        o.splice(a, 0, clave)
        if (o.join() !== orden.join()) orden = o
    }

    Repeater {
        // las filas no se rehacen al ordenar: cada una sabe su clave y viaja a su sitio
        model: l.claves === "" ? [] : l.claves.split(",")
        Item {
            id: f
            required property string modelData
            readonly property var dato: l.elementos.find((e) => e.clave === modelData) || ({})
            readonly property int sitio: Math.max(0, l.orden.indexOf(modelData))
            readonly property bool enMano: l.cogida === modelData
            property bool lista: false
            property real alzada: enMano ? 1 : 0
            Behavior on alzada { SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.005 } }
            width: l.width; height: l.alto
            z: alzada > 0.02 ? 2 : 1
            scale: 1 + 0.018 * alzada
            Component.onCompleted: { y = Qt.binding(() => f.sitio * l.alto); lista = true }
            Behavior on y { enabled: f.lista && !f.enMano; SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.2 } }

            Rectangle {   // separador
                visible: f.sitio > 0; opacity: 1 - f.alzada
                x: 16; width: parent.width - 32; height: 1
                color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0.08, 0.08, 0.16, 0.08)
            }
            RectangularShadow {
                anchors.fill: placa; radius: placa.radius; opacity: f.alzada; visible: f.alzada > 0.01
                blur: 28; offset.y: 10; color: Qt.rgba(0.03, 0.04, 0.13, Estilo.oscuro ? 0.5 : 0.2)
            }
            Rectangle {
                id: placa
                anchors.fill: parent; anchors.margins: 4; radius: 11
                color: Estilo.oscuro ? "#3A3754" : "#FFFFFF"; opacity: f.alzada
            }
            Rectangle {
                anchors.fill: placa; radius: placa.radius; color: Estilo.hover
                visible: zona.containsMouse && l.cogida === ""
            }
            MouseArea {
                id: zona
                anchors.fill: parent; hoverEnabled: true; preventStealing: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real agarre: 0
                onPressed: (m) => { agarre = m.y; f.lista = false; const y = f.y; f.y = y; f.lista = true; l.cogida = f.modelData }
                onPositionChanged: (m) => {
                    if (!pressed) return
                    const y = Math.max(-6, Math.min(l.height - l.alto + 6, mapToItem(l, m.x, m.y).y - agarre))
                    f.y = y
                    l.mover(f.modelData, Math.max(0, Math.min(l.orden.length - 1, Math.round(y / l.alto))))
                }
                function dejar() {
                    if (l.cogida !== f.modelData) return
                    const antes = l.elementos.map((e) => e.clave).join()
                    l.quieta = false; calma.restart()
                    l.cogida = ""
                    f.y = Qt.binding(() => f.sitio * l.alto)
                    if (l.orden.join() !== antes) l.ordenar(l.orden)
                }
                onReleased: dejar()
                onCanceled: dejar()
            }
            Row {
                x: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 14
                Grid {
                    anchors.verticalCenter: parent.verticalCenter; columns: 2; spacing: 2.6; opacity: 0.4
                    Repeater { model: 6; Rectangle { width: 2.8; height: 2.8; radius: 1.4; color: Estilo.texto; antialiasing: true } }
                }
                Icono { anchors.verticalCenter: parent.verticalCenter; nombre: l.iconos[f.modelData] || ""; lado: 19
                    color: Estilo.texto; opacity: f.dato.activo ? 0.9 : 0.45
                    Behavior on opacity { NumberAnimation { duration: Estilo.normal } } }
                Texto { anchors.verticalCenter: parent.verticalCenter; text: f.dato.nombre || ""; font.weight: Font.Medium
                    opacity: f.dato.activo ? 1 : 0.6
                    Behavior on opacity { NumberAnimation { duration: Estilo.normal } } }
            }
            Interruptor {
                anchors.right: parent.right; anchors.rightMargin: 16
                activo: !!f.dato.activo; onCambiar: (v) => l.encender(f.modelData, v)
            }
        }
    }
}
