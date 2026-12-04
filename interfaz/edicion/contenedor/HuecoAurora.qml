import QtQuick
import QtQuick.Shapes
import org.kde.plasma.private.containmentlayoutmanager as ContainmentLayoutManager

// Aurora: hueco donde caerá el widget al arrastrarlo (cristal con borde de rayas y «Suelta aquí»).
ContainmentLayoutManager.ItemContainer {
    id: hueco
    enabled: false
    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.InOutQuad } }

    Rectangle {
        x: 6; y: 6; width: hueco.width - 12; height: hueco.height - 12
        radius: 22; antialiasing: true
        color: Qt.rgba(1, 1, 1, 0.08)
    }
    Shape {
        x: 6; y: 6; width: hueco.width - 12; height: hueco.height - 12
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Qt.rgba(1, 1, 1, 0.7); strokeWidth: 2; fillColor: "transparent"
            strokeStyle: ShapePath.DashLine; dashPattern: [4, 3]
            PathRectangle { x: 1; y: 1; width: hueco.width - 14; height: hueco.height - 14; radius: 21 }
        }
    }
    Row {
        anchors.centerIn: parent
        spacing: 8
        visible: hueco.width > 120 && hueco.height > 50
        Glifo { nombre: "mas"; width: 16; height: 16; grosor: 2; color: "white"; anchors.verticalCenter: parent.verticalCenter }
        Text { text: "Suelta aquí"; color: "white"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25); renderType: Text.QtRendering }
    }
}
