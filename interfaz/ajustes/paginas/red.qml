import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "red"
    // las conexiones que funcionan (o todas, si no funciona ninguna)
    readonly property var conexiones: {
        var cs = p.d.conexiones || [], ok = cs.filter(function (c) { return c.conectado })
        return ok.length ? ok : cs
    }
    Repeater {
        model: p.conexiones
        Grupo {
            required property var modelData
            titulo: modelData.tipo
            Fila {
                iconoCuadro: modelData.tipo === "Cable" ? "cable" : "wifi"
                titulo: modelData.conectado ? (modelData.tipo === "Cable" ? "Conectado por cable" : modelData.nombre) : "Sin conexión"
                negrita: true
                subtitulo: modelData.conectado ? "Internet funcionando" : (modelData.tipo === "Cable" ? "Revisa el cable o el router" : "Conéctate a una red en Wi-Fi")
                Estado { bien: modelData.conectado }
            }
            Fila { visible: modelData.conectado; titulo: "Dirección IP"; Texto { text: modelData.ip; color: Estilo.suave; font.family: "JetBrains Mono"; font.pixelSize: 13 } }
            Fila { visible: modelData.conectado; titulo: "Router"; Texto { text: modelData.puerta; color: Estilo.suave; font.family: "JetBrains Mono"; font.pixelSize: 13 } }
            Fila { visible: modelData.conectado; titulo: "DNS"; Texto { text: modelData.dns; color: Estilo.suave; font.family: "JetBrains Mono"; font.pixelSize: 13 } }
        }
    }
    Grupo {
        titulo: "VPN"
        visible: (p.d.vpn || []).length > 0
        Repeater {
            model: p.d.vpn || []
            Fila {
                required property var modelData
                icono: "vpn"; titulo: modelData.nombre
                subtitulo: modelData.activa ? "Conectada" : "Desconectada"
                Interruptor { activo: modelData.activa; onCambiar: (v) => aj.hacer("vpn", [modelData.nombre, v]) }
            }
        }
    }
    Grupo {
        titulo: "Opciones"
        Fila { titulo: "Avanzado"; subtitulo: "Añadir una VPN, IP fija, DNS, proxy…"; pulsable: true; flecha: true
            onPulsado: aj.hacer("kcm", ["kcm_networkmanagement"]) }
    }
}
