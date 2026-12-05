/*
    Aurora — panel de widgets del escritorio (sustituye al cajón «Elementos gráficos» de Plasma).
    Lo pone aurora-bloqueo (sincronizar) en su copia del paquete de escritorio de Plasma.

    Cristal, buscador, categorías y tarjetas con vista previa. Verde = ya está en el escritorio;
    violeta = pulsa para añadirlo. Se arrastra al escritorio o se pulsa. Las piezas internas de la
    barra y del dock (App activa, Fin del menú, Separador…) no salen aquí.
*/
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Window

import org.kde.plasma.core as PlasmaCore
import org.kde.kwindowsystem
import org.kde.kirigami as Kirigami

import org.kde.plasma.private.shell

Item {
    id: main

    // márgenes transparentes alrededor del cristal (la ventana del panel no tiene fondo)
    readonly property real margen: 14
    readonly property real huecoDock: 96
    width: 404 + 2 * margen
    height: 800

    opacity: draggingWidget ? 0.55 : 1
    Behavior on opacity { NumberAnimation { duration: 150 } }

    property QtObject containment
    property PlasmaCore.Dialog sidePanel
    property bool draggingWidget: false
    property bool preventWindowHide: draggingWidget
    property bool outputOnly: draggingWidget
    onPreventWindowHideChanged: {
        if (!preventWindowHide && sidePanel && !sidePanel.active) sidePanel.requestActivate()
    }

    signal closed()
    onClosed: {
        if (root.widgetExplorer.containment &&
            root.widgetExplorer.containment.containmentType == 1 &&
            !root.widgetExplorer.containment.userConfiguring) {
            root.widgetExplorer.containment.internalAction("configure").trigger()
        }
    }
    onVisibleChanged: if (!visible) KWindowSystem.showingDesktop = false

    Component.onCompleted: {
        if (!root.widgetExplorer) root.widgetExplorer = widgetExplorerComponent.createObject(root)
        root.widgetExplorer.containment = main.containment
        buscador.forceActiveFocus()
    }
    Component.onDestruction: {
        if (pendingUninstallTimer.running) {
            widgetExplorer.widgetsModel.filterQuery = ""
            widgetExplorer.widgetsModel.filterType = ""
            widgetExplorer.widgetsModel.searchTerm = ""
        } else {
            root.widgetExplorer.destroy()
            root.widgetExplorer = null
        }
    }
    Component {
        id: widgetExplorerComponent
        WidgetExplorer { onShouldClose: main.closed() }
    }

    readonly property bool oscuro: Kirigami.Theme.textColor.hslLightness > 0.5
    readonly property color tx: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color tx2: oscuro ? Qt.rgba(235 / 255, 233 / 255, 1, 0.58) : "#6B6A80"
    readonly property color ac: oscuro ? "#9A7BFF" : "#7B4DFF"
    readonly property color pista: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.07)
    readonly property color til: oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.46)
    readonly property color tilBorde: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.6)

    // ── Catálogo de Aurora (textos en español natural) ────────────────────
    readonly property var aurora: [
        { id: "org.aurora.calendario",   vista: "calendario",   nombre: "Calendario",      desc: "El mes de un vistazo",          cat: "Productividad" },
        { id: "org.aurora.equipo",       vista: "equipo",       nombre: "Equipo",          desc: "Procesador, gráfica y memoria", cat: "Sistema" },
        { id: "org.aurora.ia",           vista: "ia",           nombre: "Pregunta rápida", desc: "Escríbele a Auraxia",           cat: "Auraxia" },
        { id: "org.aurora.portapapeles", vista: "portapapeles", nombre: "Portapapeles",    desc: "Lo último que copiaste",        cat: "Productividad" },
        { id: "org.aurora.proyectos",    vista: "proyectos",    nombre: "Proyectos",       desc: "Tus repos y cambios",           cat: "Productividad" },
        { id: "org.aurora.servidores",   vista: "servidores",   nombre: "Servidores",      desc: "Estado de tus VPS",             cat: "Sistema" },
        { id: "org.aurora.foco",         vista: "foco",         nombre: "Foco",            desc: "Temporizador sin avisos",       cat: "Productividad" },
        { id: "org.aurora.red",          vista: "red",          nombre: "Red",             desc: "Bajada y subida",               cat: "Sistema" }
    ]
    // piezas de la barra y del dock: no se ponen en el escritorio
    readonly property var internos: ["org.aurora.appactiva", "org.aurora.boton", "org.aurora.finmenu", "org.aurora.separador",
        "org.aurora.dock", "org.aurora.menu", "org.aurora.control", "org.aurora.avisos", "org.aurora.energia",
        "org.aurora.mimovil", "org.aurora.reloj", "org.kde.plasma.panelspacer", "org.kde.plasma.marginsseparator",
        "org.kde.plasma.appmenu", "org.kde.plasma.systemtray", "org.kde.plasma.icontasks", "org.kde.plasma.taskmanager",
        "org.kde.plasma.windowlist", "org.kde.plasma.pager", "org.kde.plasma.showdesktop", "org.kde.plasma.kickoff",
        "org.kde.plasma.kicker", "org.kde.plasma.kickerdash", "org.kde.plasma.showActivityManager", "org.kde.plasma.minimizeall",
        "org.kde.plasma.private.systemtray", "org.kde.plasma.trash", "org.kde.plasma.lock_logout"]
    readonly property var categorias: ["Todos", "Productividad", "Sistema", "Auraxia", "Más"]
    property string categoria: "Todos"

    // lo que da Plasma (para saber cuántos hay puestos y para «Más»)
    property var plasma: []
    Instantiator {
        id: lector
        model: null
        delegate: QtObject {
            readonly property string pluginName: model.pluginName
            readonly property string name: model.name
            readonly property string description: model.description
            readonly property var decoration: model.decoration
            readonly property int running: model.running
            readonly property bool isSupported: model.isSupported
        }
        onObjectAdded: recontar.restart()
        onObjectRemoved: recontar.restart()
    }
    Timer { id: modeloListo; interval: 20; running: true; onTriggered: lector.model = widgetExplorer.widgetsModel }
    Timer {
        id: recontar
        interval: 30
        onTriggered: {
            const l = []
            for (let i = 0; i < lector.count; i++) {
                const o = lector.objectAt(i)
                if (o) l.push({ id: o.pluginName, nombre: o.name, desc: o.description, icono: o.decoration, puestos: o.running, vale: o.isSupported })
            }
            main.plasma = l
        }
    }
    // los «running» cambian al añadir/quitar: se vuelve a contar a menudo mientras el panel está abierto
    Timer { interval: 700; repeat: true; running: main.visible; onTriggered: recontar.restart() }

    function puestos(id) {
        for (const p of plasma) if (p.id === id) return p.puestos
        return 0
    }
    function coincide(t) { const q = buscador.text.trim().toLowerCase(); return q === "" || t.toLowerCase().indexOf(q) >= 0 }
    readonly property var lista: {
        plasma; categoria; buscador.text
        const r = []
        if (categoria !== "Más") {
            for (const a of aurora) {
                if ((categoria === "Todos" || a.cat === categoria) && (coincide(a.nombre) || coincide(a.desc)))
                    r.push({ id: a.id, vista: a.vista, nombre: a.nombre, desc: a.desc, icono: "", puestos: puestos(a.id) })
            }
        }
        if (categoria === "Más" || (categoria === "Todos" && buscador.text.trim() !== "")) {
            for (const p of plasma) {
                if (p.id.startsWith("org.aurora.") || internos.indexOf(p.id) >= 0 || !p.vale) continue
                if (coincide(p.nombre) || coincide(p.desc))
                    r.push({ id: p.id, vista: "", nombre: p.nombre, desc: p.desc, icono: p.icono, puestos: p.puestos })
            }
        }
        return r
    }

    function anadir(id) { widgetExplorer.addApplet(id) }

    QQC2.Action { shortcut: "Escape"; onTriggered: buscador.text.length > 0 ? buscador.text = "" : main.closed() }

    // ── Cristal ───────────────────────────────────────────────────────────
    Item {
        id: cuerpo
        x: main.margen; y: main.margen
        width: main.width - 2 * main.margen
        height: main.height - main.margen - main.huecoDock
        Vidrio { anchors.fill: parent; radio: 28; oscuro: main.oscuro }

        Item {
            id: cabeza
            x: 20; y: 18; width: parent.width - 40; height: pistaCat.y + pistaCat.height + 4
            Text {
                text: "Widgets"; color: main.tx
                font.family: "Sora"; font.pixelSize: 21; font.weight: Font.DemiBold; renderType: Text.QtRendering
            }
            Rectangle {
                anchors.right: parent.right; y: -1
                width: 30; height: 30; radius: 15; antialiasing: true
                color: cerrarRaton.containsMouse ? (main.oscuro ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.8)) : main.til
                border.width: 1; border.color: main.tilBorde
                Glifo { anchors.centerIn: parent; nombre: "x"; width: 14; height: 14; grosor: 1.8; color: main.tx2 }
                MouseArea { id: cerrarRaton; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: main.closed() }
            }
            // buscador
            Rectangle {
                y: 44; width: parent.width; height: 36; radius: 18; antialiasing: true
                color: main.til; border.width: 1; border.color: buscador.activeFocus ? main.ac : main.tilBorde
                Glifo { x: 14; anchors.verticalCenter: parent.verticalCenter; nombre: "lupa"; width: 15; height: 15; grosor: 1.7; color: main.tx2 }
                TextInput {
                    id: buscador
                    x: 38; width: parent.width - 52; anchors.verticalCenter: parent.verticalCenter
                    color: main.tx; selectionColor: main.ac; selectedTextColor: "white"
                    font.family: "Inter"; font.pixelSize: 13; renderType: Text.QtRendering
                    clip: true
                    Text { visible: !parent.text; text: "Buscar widgets"; color: main.tx2; font: parent.font; renderType: Text.QtRendering }
                    Keys.onReturnPressed: if (main.lista.length > 0) main.anadir(main.lista[0].id)
                }
            }
            // categorías
            Flow {
                id: flujoCat
                y: 92; width: parent.width; spacing: 4
                Repeater {
                    model: main.categorias
                    Rectangle {
                        readonly property bool on: main.categoria === modelData
                        width: txtCat.implicitWidth + 24; height: 28; radius: 14; antialiasing: true
                        color: on ? (main.oscuro ? Qt.rgba(1, 1, 1, 0.92) : "white") : (catRaton.containsMouse ? main.pista : "transparent")
                        Text { id: txtCat; anchors.centerIn: parent; text: modelData
                            color: parent.on ? "#16152B" : main.tx
                            font.family: "Inter"; font.pixelSize: 13; font.weight: parent.on ? Font.DemiBold : Font.Medium; renderType: Text.QtRendering }
                        MouseArea { id: catRaton; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { main.categoria = modelData; rejilla.contentY = 0 } }
                    }
                }
            }
            Text {
                id: pistaCat
                y: flujoCat.y + flujoCat.height + 14
                text: "ARRASTRA AL ESCRITORIO O PULSA +"
                color: main.tx2; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold; font.letterSpacing: 0.4
                renderType: Text.QtRendering
            }
        }

        Flickable {
            id: rejilla
            x: 0; y: cabeza.y + cabeza.height
            width: parent.width; height: parent.height - y
            clip: true
            contentHeight: tarjetas.height + 28
            boundsBehavior: Flickable.StopAtBounds
            QQC2.ScrollBar.vertical: QQC2.ScrollBar { policy: QQC2.ScrollBar.AsNeeded }

            Grid {
                id: tarjetas
                x: 20; y: 10
                columns: 2; spacing: 12
                Repeater {
                    model: main.lista
                    delegate: Tarjeta {}
                }
            }
            Text {
                visible: main.lista.length === 0
                anchors.horizontalCenter: parent.horizontalCenter; y: 40
                text: "No hay widgets con ese nombre"; color: main.tx2
                font.family: "Inter"; font.pixelSize: 13; renderType: Text.QtRendering
            }
        }
        // degradado abajo: la lista se funde con el borde
        Rectangle {
            anchors.bottom: parent.bottom; x: 1; width: parent.width - 2; height: 40
            radius: 28
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: main.oscuro ? Qt.rgba(0.09, 0.08, 0.17, 0.55) : Qt.rgba(0.94, 0.95, 1, 0.55) }
            }
        }
    }

    component Tarjeta: Rectangle {
        id: t
        required property var modelData
        readonly property bool puesto: modelData.puestos > 0
        width: (cuerpo.width - 40 - 12) / 2
        height: 112 + 20 + 58
        radius: 18; antialiasing: true
        color: tRaton.containsMouse ? (main.oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.66)) : main.til
        border.width: tRaton.containsMouse ? 2 : 1
        border.color: tRaton.containsMouse ? main.ac : main.tilBorde
        Behavior on color { ColorAnimation { duration: 120 } }

        Rectangle {
            id: marco
            x: 10; y: 10; width: parent.width - 20; height: 112; radius: 12; antialiasing: true
            color: main.oscuro ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(1, 1, 1, 0.28)
            clip: true
            Loader {
                anchors.centerIn: parent
                active: t.modelData.vista !== ""
                sourceComponent: VistaWidget {
                    tipo: t.modelData.vista; oscuro: main.oscuro
                    scale: Math.min((marco.width - 16) / width, (marco.height - 16) / height)
                }
            }
            Kirigami.Icon {
                visible: t.modelData.vista === ""
                anchors.centerIn: parent; width: 56; height: 56
                source: t.modelData.icono
            }
        }
        Column {
            x: 13; y: marco.y + marco.height + 9; width: parent.width - 26; spacing: 2
            Text { width: parent.width; text: t.modelData.nombre; elide: Text.ElideRight; color: main.tx
                font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold; renderType: Text.QtRendering }
            Text { width: parent.width; text: t.modelData.desc; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                color: main.tx2; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium; renderType: Text.QtRendering }
        }
        // insignia: verde = ya está; violeta = añadir
        Rectangle {
            x: parent.width - 18; y: -6; width: 24; height: 24; radius: 12; antialiasing: true
            color: t.puesto ? "#30D158" : main.ac
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.35)
            Glifo { anchors.centerIn: parent; nombre: t.puesto ? "visto" : "mas"; width: 13; height: 13; grosor: 2.2; color: "white" }
        }

        MouseArea {
            id: tRaton
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: main.anadir(t.modelData.id)
        }
        // arrastrar al escritorio (el escritorio enseña el hueco donde caerá)
        Item {
            id: arrastre
            anchors.fill: parent
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.MoveAction | Qt.LinkAction
            Drag.mimeData: { "text/x-plasmoidservicename": t.modelData.id }
            Drag.onDragStarted: { KWindowSystem.showingDesktop = true; main.draggingWidget = true }
            Drag.onDragFinished: main.draggingWidget = false
            DragHandler {
                id: manejador
                target: null
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.TouchScreen | PointerDevice.Stylus
                onActiveChanged: if (active) {
                    marco.grabToImage(function(res) {
                        if (!manejador.active) return
                        arrastre.Drag.imageSource = res.url
                        arrastre.Drag.active = true
                    }, Qt.size(marco.width * 1.4, marco.height * 1.4))
                } else {
                    arrastre.Drag.active = false
                    arrastre.Drag.imageSource = ""
                }
            }
        }
    }
}
