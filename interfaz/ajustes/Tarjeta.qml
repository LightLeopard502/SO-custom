import QtQuick
import Aurora

Rectangle {
    id: t
    default property alias filas: col.data
    height: col.implicitHeight
    radius: 12
    color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.045) : "#FFFFFF"
    border.color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0.08, 0.08, 0.16, 0.08)
    Column { id: col; width: parent.width }
}
