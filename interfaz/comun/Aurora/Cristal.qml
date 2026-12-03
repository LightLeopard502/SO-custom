import QtQuick

// Tarjeta de cristal de Aurora: fondo translúcido, borde fino y una línea de luz arriba.
// «popup: true» = cristal más opaco, para lo que flota solo encima del escritorio.
Rectangle {
    id: c
    property bool popup: false
    property bool conBrillo: true
    radius: popup ? Estilo.radioPopup : Estilo.radioTarjeta
    color: popup ? Estilo.cristalPopup : Estilo.cristal
    border.color: Estilo.borde
    border.width: 1
    Behavior on color { ColorAnimation { duration: Estilo.lenta } }
    Rectangle {     // línea de luz
        visible: c.conBrillo
        x: c.radius * 0.6; y: 1; width: c.width - c.radius * 1.2; height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.5; color: Estilo.brillo }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
