pragma Singleton
import QtQuick

// Estilo común de Aurora: los mismos colores, cristal, radios, letras y animaciones en
// el centro de control, Aspecto de Aurora, el indicador de volumen/brillo, el lanzador...
// Cada programa pone «oscuro» según el modo actual; todo lo demás sale de aquí.
// El centro de control (widget de Plasma) usa estos mismos valores copiados en su Panel.qml.
QtObject {
    property bool oscuro: false

    // --- colores (los mismos que los esquemas AuroraClaro / AuroraOscuro)
    readonly property color acento: oscuro ? "#A58BFF" : "#7B4DFF"
    readonly property color fondo: oscuro ? "#16152A" : "#F4F3FA"
    readonly property color texto: oscuro ? "#F2F2FA" : "#1D1D2B"
    readonly property color suave: oscuro ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.50)
    readonly property color apagado: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.07)
    readonly property color hover: oscuro ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04)
    readonly property color verde: "#34C759"
    readonly property color rojo: "#FF453A"

    // --- cristal
    // tarjeta / casilla encima de otro cristal (dentro de un popup o de una ventana)
    readonly property color cristal: oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.62)
    // popup suelto encima del escritorio (indicador de volumen, menús propios)
    readonly property color cristalPopup: oscuro ? Qt.rgba(0.145, 0.141, 0.247, 0.88) : Qt.rgba(0.984, 0.984, 1, 0.90)
    readonly property color borde: oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)
    // línea de luz en el borde de arriba del cristal (da el relieve)
    readonly property color brillo: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.9)
    readonly property color sombra: oscuro ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(0.1, 0.08, 0.25, 0.16)

    // --- formas
    readonly property int radioVentana: 12
    readonly property int radioTarjeta: 18
    readonly property int radioCasilla: 22      // = widgets del escritorio (tema de Plasma)
    readonly property int radioPopup: 18        // = ventanitas de la barra (tema de Plasma)
    readonly property int radioControl: 9

    // --- letras
    readonly property string letra: "Inter"
    readonly property string letraTitulo: "Sora"
    readonly property int tamTexto: 13
    readonly property int tamNota: 11
    readonly property int tamTitulo: 15

    // --- animaciones (medidas del vídeo de referencia; todas iguales en todo Aurora)
    readonly property int rapida: 110      // pulsar, hover
    readonly property int normal: 180      // colores, interruptores
    readonly property int lenta: 260       // abrir / cerrar paneles
    readonly property int entrada: 80      // lupa del dock: entra
    readonly property int salida: 110      // lupa del dock: sale
    readonly property int curva: Easing.OutCubic
    readonly property int curvaMuelle: Easing.OutBack

    // --- iconos comunes (iconos/<nombre>.svg blanco, iconos/<nombre>-n.svg oscuro)
    function icono(nombre, blanco) {
        return Qt.resolvedUrl("iconos/" + nombre + (blanco ? "" : "-n") + ".svg")
    }
}
