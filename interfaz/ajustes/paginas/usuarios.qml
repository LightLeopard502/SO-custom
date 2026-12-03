import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "usuarios"
    Tarjeta {
        width: parent.width
        Item {
            width: parent.width; height: 170
            Column {
                anchors.centerIn: parent; spacing: 10
                Item {
                    width: 76; height: 76; anchors.horizontalCenter: parent.horizontalCenter
                    Forma { anchors.fill: parent; colores: ventana.degradadoAuraxia; posiciones: [0, 0.55, 1] }
                    Texto { anchors.centerIn: parent; text: p.d.iniciales || ""; color: "white"
                        font.family: "Sora"; font.weight: Font.DemiBold; font.pixelSize: 28 }
                }
                Texto { anchors.horizontalCenter: parent.horizontalCenter; text: p.d.nombre || ""
                    font.family: "Sora"; font.weight: Font.DemiBold; font.pixelSize: 18 }
                Texto { anchors.horizontalCenter: parent.horizontalCenter
                    text: (p.d.usuario || "") + (p.d.admin ? " · administrador" : ""); color: Estilo.suave; font.pixelSize: 13 }
            }
        }
    }
    Grupo {
        titulo: "Tu cuenta"
        Fila { titulo: "Cambiar la contraseña"; pulsable: true; flecha: true; onPulsado: aj.hacer("kcm", ["kcm_users"]) }
        Fila { titulo: "Cambiar la foto o el nombre"; pulsable: true; flecha: true; onPulsado: aj.hacer("kcm", ["kcm_users"]) }
    }
    Grupo {
        titulo: "Otras personas"
        Fila { titulo: "Añadir otra cuenta en este equipo"; pulsable: true; flecha: true; onPulsado: aj.hacer("kcm", ["kcm_users"]) }
    }
}
