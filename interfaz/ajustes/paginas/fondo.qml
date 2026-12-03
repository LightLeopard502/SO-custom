import QtQuick
import QtQuick.Dialogs
import Aurora
import ".."

Pagina {
    id: p
    pagina: "fondo"
    component Muestra: Column {
        id: m
        property string clave
        property string texto
        property string nota
        property var imagenes: []
        readonly property bool elegida: p.d.fondo === clave
        signal elegir()
        spacing: 8
        width: (parent.width - 24) / 3
        Item {
            width: parent.width; height: width * 9 / 16
            Rectangle {
                id: marco
                anchors.fill: parent; radius: 12; clip: true
                color: Estilo.oscuro ? "#0E0D1C" : "#DCDDF0"
                Row {
                    anchors.fill: parent; anchors.margins: 0
                    Repeater {
                        model: m.imagenes
                        Image { required property var modelData
                            width: marco.width / Math.max(1, m.imagenes.length); height: marco.height
                            source: modelData; fillMode: Image.PreserveAspectCrop; smooth: true; mipmap: true }
                    }
                }
                Texto { anchors.centerIn: parent; visible: m.imagenes.length === 0; text: "+"; font.pixelSize: 34; color: Estilo.suave }
            }
            // esquinas redondeadas limpias: marco del color de la tarjeta encima
            Forma { anchors.fill: parent; anchors.margins: -3; relleno: "transparent"; radio: 15
                borde: m.elegida ? "#8B5CFF" : (Estilo.oscuro ? "#1C1B31" : "#FFFFFF"); grosorBorde: m.elegida ? 3 : 4 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: m.elegir() }
        }
        Texto { anchors.horizontalCenter: parent.horizontalCenter; text: m.texto; font.weight: Font.DemiBold }
        Texto { anchors.horizontalCenter: parent.horizontalCenter; text: m.nota; font.pixelSize: 12; color: Estilo.suave }
    }
    Tarjeta {
        width: parent.width
        Item {
            width: parent.width; height: filaM.implicitHeight + 40
            Row {
                id: filaM
                x: 20; y: 20; width: parent.width - 40; spacing: 12
                Muestra { clave: "dinamico"; texto: "Dinámico"; nota: "Cambia con la luz del día"; imagenes: p.d.momentos || []
                    onElegir: aj.hacer("fondo", ["dinamico"]) }
                Muestra { clave: "clasico"; texto: "Aurora"; nota: "El de siempre"; imagenes: p.d.clasico ? [p.d.clasico] : []
                    onElegir: aj.hacer("fondo", ["clasico"]) }
                Muestra { clave: "propio"; texto: "Tu imagen"; nota: p.d.propio ? "Pulsa para cambiarla" : "Elige una foto tuya"
                    imagenes: p.d.propio ? [p.d.propio] : []
                    onElegir: p.d.propio && p.d.fondo !== "propio" ? aj.hacer("fondo", ["propio"]) : elegirImagen.open() }
            }
        }
    }
    Row {
        anchors.right: parent.right
        Boton { texto: "Elegir imagen…"; icono: "carpeta"; onPulsado: elegirImagen.open() }
    }
    FileDialog {
        id: elegirImagen
        title: "Elige una imagen para el fondo"
        nameFilters: ["Imágenes (*.jpg *.jpeg *.png *.webp)"]
        onAccepted: aj.hacer("fondo-propio", [String(selectedFile)])
    }
}
