import QtQuick
import QtQuick.Window

// Icono vectorial de Ajustes pintado del color que se pida, al tamaño exacto (siempre nítido).
Item {
    id: ic
    property string nombre
    property color color: "white"
    property real lado: 16
    width: lado; height: lado
    implicitWidth: lado; implicitHeight: lado
    readonly property real dpr: Math.max(2, Screen.devicePixelRatio)
    Image {
        anchors.fill: parent
        sourceSize: Qt.size(Math.ceil(ic.lado * ic.dpr), Math.ceil(ic.lado * ic.dpr))
        source: ic.nombre ? "image://icono/" + ic.nombre + "/" + ic.color.toString().replace("#", "").slice(-6) : ""
        smooth: true
        fillMode: Image.PreserveAspectFit
    }
}
