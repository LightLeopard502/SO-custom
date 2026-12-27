import QtQuick
import QtCore
import Qt.labs.folderlistmodel
import org.kde.plasma.plasma5support as P5Support

// Modo de Aurora en marcha (examen, cine, concentración). Lo escribe aurora-modo en un archivo
// pequeño; se lee solo cuando ese archivo aparece, cambia o se borra, sin mirar cada poco.
Item {
    id: m
    property var estado: ({})
    property string visto: "-"
    function mirar() {
        var v = archivo.count > 0 ? archivo.get(0, "fileModified").getTime() + "/" + archivo.get(0, "fileSize") : ""
        if (v === visto) return
        visto = v
        if (v === "") estado = ({})
        else exe.connectSource("sh -c 'cat \"${XDG_RUNTIME_DIR:-/tmp}/aurora-modo.json\"' # " + v)
    }
    FolderListModel {
        id: archivo
        folder: StandardPaths.writableLocation(StandardPaths.RuntimeLocation)
        nameFilters: ["aurora-modo.json"]
        showDirs: false
        onStatusChanged: if (status === FolderListModel.Ready) m.mirar()
        onCountChanged: m.mirar()
        onDataChanged: m.mirar()
    }
    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (f, d) => {
            disconnectSource(f)
            try { m.estado = JSON.parse(d["stdout"]) } catch (e) { m.estado = ({}) }
        }
    }
}
