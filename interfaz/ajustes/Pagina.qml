import QtQuick
import QtQuick.Controls
import Aurora

// Contenido de una página: columna centrada (como mucho 720 px) que se desplaza.
Flickable {
    id: pag
    default property alias contenido: col.data
    property string pagina
    readonly property var d: (aj.datos[pagina] || {})
    readonly property bool cargada: aj.datos[pagina] !== undefined
    contentWidth: width
    contentHeight: col.implicitHeight + 56 + 60
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
    Column {
        id: col
        width: Math.min(720, pag.width - 64)
        x: Math.round((pag.width - width) / 2)
        y: 68     // debajo de la barra flotante de cristal (la página pasa por detrás)
        spacing: 22
        opacity: pag.cargada ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
    }
    // mientras lee por primera vez
    Texto {
        anchors.centerIn: parent; visible: !pag.cargada
        text: "Cargando…"; color: Estilo.suave
    }
}
