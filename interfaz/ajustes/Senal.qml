import QtQuick
import Aurora

// Fuerza de la señal Wi-Fi (1 a 3 arcos encendidos). Vectorial.
Icono {
    property int barras: 3
    nombre: "senal" + Math.max(1, Math.min(3, barras))
    lado: 20
    color: Estilo.texto
    opacity: 0.85
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
}
