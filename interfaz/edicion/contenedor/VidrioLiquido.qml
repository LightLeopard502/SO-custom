import QtQuick
import QtQuick.Window

// Vidrio líquido de Aurora: el fondo de pantalla visto a través de una pieza de vidrio con el canto
// redondo (dobla lo de detrás y brilla). Sustituye al recorte + velo + borde de antes: va todo en una
// pasada y solo se redibuja cuando algo cambia.
// Usa las dos imágenes que prepara aurora-fondo: fondo-cristal.png (muy desenfocada) y fondo-vidrio.jpg.
// El original está en interfaz/vidrio; los demás son copias (herramientas/generar-vidrio.sh).
Item {
    id: v
    property url fondo: ""                       // …/aurora/fondo-cristal.png
    property real radio: 22
    property bool oscuro: false
    property color velo: "transparent"           // tinte (su opacidad = lo tapado que queda)
    property point origen: Qt.point(0, 0)        // esquina de esta pieza en la pantalla
    property size pantalla: Qt.size(Screen.width, Screen.height)
    property real altoCaja: height               // alto sin el piquito
    property real pico: -1                       // centro del piquito; -1 = sin él
    property point raton: Qt.point(-999, -999)
    property real luz: 0                         // 0..1, la luz del borde que sigue al ratón
    readonly property bool conEfectos: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property bool lista: conEfectos && borrosa.lista && vidrio.status !== ShaderEffect.Error
    visible: lista

    FondoCristal { id: borrosa; visible: false; fillMode: Image.Stretch; source: v.conEfectos ? v.fondo : "" }
    // si todavía no está (justo después de actualizar), el canto usa también la desenfocada
    FondoCristal { id: clara; visible: false; fillMode: Image.Stretch
        source: v.conEfectos ? String(v.fondo).replace("fondo-cristal.png", "fondo-vidrio.jpg") : "" }

    ShaderEffect {
        id: vidrio
        anchors.fill: parent
        property var esmerilado: borrosa
        property var nitido: clara.lista ? clara : borrosa
        property real radio: v.radio
        property real bisel: 17
        property real lente: 30
        property real aber: 0.05
        property real brillo: v.oscuro ? 0.50 : 0.80
        property real oscuro: v.oscuro ? 1 : 0
        property real luz: v.luz
        property real pico: v.pico
        property size tam: Qt.size(v.width, v.height)
        property size caja: Qt.size(v.width, v.altoCaja)
        property point origen: v.origen
        property size pantalla: v.pantalla
        property size imagen: Qt.size(Math.max(1, borrosa.implicitWidth), Math.max(1, borrosa.implicitHeight))
        property point raton: v.raton
        property color velo: v.velo
        fragmentShader: "vidrio.frag.qsb"
    }
}
