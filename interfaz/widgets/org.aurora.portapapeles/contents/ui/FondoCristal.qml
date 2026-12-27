import QtQuick

// Fondo de pantalla de ahora, ya desenfocado (lo prepara aurora-fondo), para el cristal de Aurora.
// Al ser una imagen pequeña y hecha de antemano, el cristal no le cuesta nada a la gráfica.
// Mismo archivo en todos los sitios que lo usan.
Image {
    property bool lista: false                      // se mantiene mientras llega la siguiente: sin parpadeos
    cache: false; asynchronous: true
    retainWhileLoading: true
    smooth: true
    fillMode: Image.PreserveAspectCrop
    onStatusChanged: {
        if (status === Image.Ready) lista = true
        else if (status === Image.Error || status === Image.Null) lista = false
    }
    // el fondo cambia poco a poco durante el día (aurora-fondo, cada 10 min)
    property int vuelta: 0
    function releer() {
        const s = String(source).replace(/\?.*$/, "")
        if (s !== "") source = s + "?" + (++vuelta)
    }
    Timer { interval: 300000; repeat: true; running: true; onTriggered: parent.releer() }
}
