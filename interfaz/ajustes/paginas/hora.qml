import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "hora"
    Tarjeta {
        width: parent.width
        Item {
            width: parent.width; height: 130
            Column {
                anchors.centerIn: parent; spacing: 4
                Texto { id: reloj; anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(new Date(), "HH:mm"); font.family: "Sora"; font.pixelSize: 44; font.weight: Font.DemiBold }
                Texto { anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.locale("es_ES").toString(new Date(), "dddd d 'de' MMMM 'de' yyyy"); color: Estilo.suave }
                Timer { interval: 5000; running: true; repeat: true; onTriggered: reloj.text = Qt.formatTime(new Date(), "HH:mm") }
            }
        }
    }
    Grupo {
        titulo: "Hora"
        Fila {
            titulo: "Poner la hora sola (por internet)"
            subtitulo: p.d.sincronizada ? "En hora" : ""
            Interruptor { activo: !!p.d.auto; onCambiar: (v) => aj.hacer("hora-auto", [v]) }
        }
        Fila {
            titulo: "Zona horaria"
            Selector {
                actual: p.d.zona || ""
                opciones: {
                    var o = (p.d.zonas || []).slice()
                    var esta = false
                    for (var i = 0; i < o.length; i++) if (o[i].clave === p.d.zona) esta = true
                    if (!esta && p.d.zona) o.unshift({ clave: p.d.zona, texto: p.d.zonaTexto })
                    return o
                }
                onElegir: (c) => aj.hacer("zona", [c])
            }
        }
    }
    Grupo {
        titulo: "Opciones"
        Fila { titulo: "Formato de fecha, idioma y otras zonas"; pulsable: true; flecha: true; onPulsado: aj.hacer("kcm", ["kcm_regionandlang"]) }
    }
}
