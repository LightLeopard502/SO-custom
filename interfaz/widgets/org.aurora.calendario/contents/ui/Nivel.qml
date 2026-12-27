import QtQuick
import org.kde.plasma.workspace.dbus as DBus

// Nivel del cristal elegido en Aspecto (0 transparente · 0,5 el de Aurora · 1 sólido), para lo que
// dibuja su propio cristal. Mismo archivo en el dock y en todos los widgets del escritorio.
Item {
    id: n
    property real nivel: 0.5
    Behavior on nivel { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    // la opacidad de siempre en el centro; hacia los lados, hasta el mínimo y el máximo de esa pieza
    function opacidad(ahora, minimo, maximo) {
        return nivel < 0.5 ? minimo + (ahora - minimo) * nivel * 2 : ahora + (maximo - ahora) * (nivel - 0.5) * 2
    }
    function pedir() {
        DBus.SessionBus.asyncCall({ service: "org.aurora.Estado", path: "/Estado", iface: "org.aurora.Estado",
                                    member: "Dar", arguments: [new DBus.string("cristal")], signature: "(s)" },
                                  (r) => { try { n.nivel = JSON.parse(String(r.value)).nivel / 100 } catch (e) {} },
                                  () => {})
    }
    Component.onCompleted: pedir()
    DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: "org.aurora.Estado"; path: "/Estado"; iface: "org.aurora.Estado"
        function dbusCambia(que) { if (String(que.value ?? que) === "cristal") n.pedir() }
    }
}
