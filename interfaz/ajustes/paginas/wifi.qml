import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "wifi"
    readonly property var actual: d.actual || null
    function icoSenal(b) { return "wifi" }

    Grupo {
        Fila {
            iconoCuadro: "wifi"; titulo: "Wi-Fi"; negrita: true
            subtitulo: !p.d.hay ? "Este equipo no tiene Wi-Fi" : (p.d.on ? "" : "Apagado")
            Interruptor { visible: !!p.d.hay; activo: !!p.d.on; onCambiar: (v) => aj.hacer("wifi-on", [v]) }
        }
        Fila {
            visible: !!p.actual
            sangria: 26
            izquierda: Icono { nombre: "ok"; lado: 15; color: "#8B5CFF" }
            titulo: p.actual ? p.actual.ssid : ""
            subtitulo: p.actual ? "Conectado · " + p.actual.banda : ""
            Icono { visible: !!(p.actual && p.actual.segura); nombre: "candado"; lado: 14; color: Estilo.suave; anchors.verticalCenter: parent.verticalCenter }
            Senal { barras: p.actual ? p.actual.barras : 0 }
            Boton { texto: "Desconectar"; onPulsado: aj.hacer("wifi-desconectar", []) }
        }
    }
    Grupo {
        visible: !!p.d.on && !!p.d.hay
        titulo: "Otras redes"
        Repeater {
            model: p.d.redes || []
            Fila {
                required property var modelData
                sangria: 26
                titulo: modelData.ssid
                subtitulo: modelData.conocida ? "Ya te has conectado antes" : ""
                pulsable: true
                onPulsado: {
                    if (modelData.segura && !modelData.conocida) { claveWifi.red = modelData.ssid; claveWifi.abrir() }
                    else aj.conectarWifi(modelData.ssid, "")
                }
                Icono { visible: modelData.segura; nombre: "candado"; lado: 14; color: Estilo.suave; anchors.verticalCenter: parent.verticalCenter }
                Senal { barras: modelData.barras }
            }
        }
        Fila {
            visible: (p.d.redes || []).length === 0
            sangria: 26; titulo: "Buscando redes…"; subtitulo: "Si no aparece la tuya, acércate al router"
        }
    }
    Row {
        visible: !!p.d.on && !!p.d.hay
        anchors.right: parent.right; spacing: 10
        Boton { texto: "Buscar otra vez"; ocupado: aj.ocupado.indexOf("wifi-buscar") >= 0; onPulsado: aj.hacer("wifi-buscar", []) }
    }
    Grupo {
        titulo: "Opciones"
        Fila { titulo: "Avanzado"; subtitulo: "DNS, proxy, IP fija y redes guardadas"; pulsable: true; flecha: true
            onPulsado: aj.hacer("kcm", ["kcm_networkmanagement"]) }
    }
}
