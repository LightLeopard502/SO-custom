import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.plasma5support as P5Support

// Datos de Aurora para los widgets (mismo archivo en todos los que lo usan): se los pide por D-Bus a
// un solo servicio, «aurora-estado servicio», en vez de abrir un programa cada pocos segundos.
// Si el servicio no contestara, se usa la orden de siempre.
Item {
    id: d
    signal llega(string que, var datos)
    function pedir(que) {
        DBus.SessionBus.asyncCall({ service: "org.aurora.Estado", path: "/Estado", iface: "org.aurora.Estado",
                                    member: "Dar", arguments: [new DBus.string(que)], signature: "(s)" },
                                  (r) => d.leer(que, String(r.value)),
                                  () => exe.connectSource("aurora-estado " + que))
    }
    function leer(que, texto) {
        var j
        try { j = JSON.parse(texto) } catch (e) { return }
        d.llega(que, j)
    }
    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, r) => {
            disconnectSource(fuente)
            d.leer(fuente.split(" ")[1], r["stdout"])
        }
    }
}
