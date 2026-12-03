import QtQuick
import Aurora

// Caja de texto sencilla (búsqueda, contraseña...).
Rectangle {
    id: c
    property alias texto: entrada.text
    property string pista
    property string icono
    property bool clave: false
    property alias entrada: entrada
    signal aceptar()
    height: 32; radius: 8
    color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0.08, 0.08, 0.16, 0.06)
    border.color: entrada.activeFocus ? "#8B5CFF" : "transparent"; border.width: 1.5
    Icono { id: ic; visible: c.icono !== ""; x: 10; anchors.verticalCenter: parent.verticalCenter
        nombre: c.icono; lado: 14; color: Estilo.suave }
    TextInput {
        id: entrada
        anchors.left: ic.visible ? ic.right : parent.left; anchors.leftMargin: ic.visible ? 8 : 12
        anchors.right: parent.right; anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        color: Estilo.texto; font.family: Estilo.letra; font.pixelSize: 14
        selectionColor: "#8B5CFF"; selectedTextColor: "white"
        echoMode: c.clave ? TextInput.Password : TextInput.Normal
        clip: true
        onAccepted: c.aceptar()
    }
    Texto { anchors.fill: entrada; visible: !entrada.text && !entrada.preeditText; text: c.pista; color: Estilo.suave }
}
