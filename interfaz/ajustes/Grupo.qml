import QtQuick
import Aurora

// Título pequeño + tarjeta blanca con filas separadas por una línea fina.
Column {
    id: g
    property string titulo
    property string nota
    default property alias filas: tarjeta.filas
    width: parent ? parent.width : 600
    spacing: 8
    Texto {
        visible: g.titulo !== ""
        x: 4; text: g.titulo
        font.pixelSize: 13; font.weight: Font.DemiBold
        color: Estilo.suave
    }
    Tarjeta { id: tarjeta; width: parent.width }
    Texto {
        visible: g.nota !== ""
        x: 4; width: parent.width - 8
        text: g.nota; wrapMode: Text.WordWrap; elide: Text.ElideNone
        font.pixelSize: 12; color: Estilo.suave
    }
}
