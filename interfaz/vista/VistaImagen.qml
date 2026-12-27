import QtQuick
import QtQuick.Window
import Aurora

Item {
    id: v
    property var d: ({})
    Loader {
        anchors.fill: parent
        anchors.margins: v.d.vector ? 24 : 0
        sourceComponent: v.d.animada ? movida : quieta
    }
    Component {
        id: quieta
        Image {
            asynchronous: true; autoTransform: true; fillMode: Image.PreserveAspectFit; mipmap: true
            sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
            source: v.d.url
        }
    }
    Component {
        id: movida
        AnimatedImage { fillMode: Image.PreserveAspectFit; source: v.d.url; smooth: true }
    }
}
