import QtQuick
import QtQuick.Window
import QtQuick.Shapes

// «Mi móvil»: asistente sencillo para ver y manejar el móvil en el PC.
Window {
    id: win
    width: 600; height: 610
    minimumWidth: 520; minimumHeight: 580
    visible: true
    title: "Mi móvil"
    color: c.fondo

    QtObject {
        id: c
        readonly property bool o: movil.oscuro
        readonly property color fondo: o ? "#14141d" : "#f4f5f9"
        readonly property color tarjeta: o ? "#1e1e2b" : "#ffffff"
        readonly property color tarjetaEncima: o ? "#262636" : "#f0eefc"
        readonly property color borde: o ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07)
        readonly property color texto: o ? "#ececf4" : "#1b1b26"
        readonly property color suave: o ? "#9d9db8" : "#686880"
        readonly property color acento: "#8b5cff"
        readonly property color ok: "#22c55e"
        readonly property color mal: "#ff6b6b"
        readonly property string titulo: "Sora"
        readonly property string cuerpo: "Inter"
    }

    component T: Text {
        color: c.texto; font.family: c.cuerpo; font.pixelSize: 14
        wrapMode: Text.WordWrap; textFormat: Text.StyledText; linkColor: c.acento
        onLinkActivated: (l) => movil.abrirEnlace(l)
    }
    component Titulo: T { font.family: c.titulo; font.pixelSize: 24; font.weight: Font.DemiBold }

    component Boton: Rectangle {
        id: b
        property string texto
        property bool principal: true
        signal pulsado()
        implicitWidth: Math.max(150, et.implicitWidth + 44); height: 42; radius: 21
        gradient: principal ? grad : null
        color: principal ? "transparent" : (zona.hovered ? c.tarjetaEncima : c.tarjeta)
        border.width: principal ? 0 : 1; border.color: c.borde
        scale: tap.pressed ? 0.96 : (zona.hovered ? 1.02 : 1)
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Gradient { id: grad; orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#5b8cff" } GradientStop { position: 0.55; color: "#8b5cff" } GradientStop { position: 1; color: "#c34cf0" } }
        T { id: et; anchors.centerIn: parent; text: b.texto; color: b.principal ? "white" : c.texto; font.weight: Font.DemiBold; wrapMode: Text.NoWrap }
        HoverHandler { id: zona; cursorShape: Qt.PointingHandCursor }
        TapHandler { id: tap; onTapped: b.pulsado() }
    }

    component Enlace: T {
        property string destino
        color: c.acento; font.weight: Font.DemiBold
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: movil.ir(parent.destino) }
    }

    // un paso numerado: «1  Ajustes → Acerca del teléfono…»
    component Paso: Row {
        property int n
        property string texto
        width: parent ? parent.width : 400; spacing: 14
        Rectangle { width: 28; height: 28; radius: 14; color: Qt.rgba(0.545, 0.36, 1, c.o ? 0.22 : 0.14)
            T { anchors.centerIn: parent; text: n; color: c.acento; font.weight: Font.Bold; font.pixelSize: 13 } }
        T { width: parent.width - 42; text: parent.texto; anchors.verticalCenter: parent.verticalCenter; lineHeight: 1.15 }
    }

    // opción grande con icono (Wi-Fi / cable)
    component Opcion: Rectangle {
        id: op
        property string icono; property string titulo; property string texto; property string etiqueta
        signal pulsado()
        width: parent ? parent.width : 400; height: 92; radius: 18
        color: zonaO.hovered ? c.tarjetaEncima : c.tarjeta
        border.width: 1; border.color: zonaO.hovered ? Qt.rgba(0.545, 0.36, 1, 0.6) : c.borde
        Behavior on color { ColorAnimation { duration: 150 } }
        Row {
            anchors.fill: parent; anchors.margins: 18; spacing: 16
            Rectangle { width: 54; height: 54; radius: 15; anchors.verticalCenter: parent.verticalCenter
                gradient: Gradient { GradientStop { position: 0; color: "#3fe0ff" } GradientStop { position: 1; color: "#8b5cff" } }
                Dibujo { anchors.centerIn: parent; que: op.icono; lado: 28 } }
            Column {
                width: parent.width - 70 - 20; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Row { spacing: 8
                    T { text: op.titulo; font.pixelSize: 16; font.weight: Font.DemiBold; wrapMode: Text.NoWrap }
                    Rectangle { visible: op.etiqueta !== ""; height: 20; width: et2.implicitWidth + 14; radius: 10; color: Qt.rgba(0.13, 0.77, 0.37, 0.16)
                        anchors.verticalCenter: parent.verticalCenter
                        T { id: et2; anchors.centerIn: parent; text: op.etiqueta; color: c.ok; font.pixelSize: 11; font.weight: Font.DemiBold; wrapMode: Text.NoWrap } } }
                T { width: parent.width; text: op.texto; color: c.suave; font.pixelSize: 13 }
            }
        }
        HoverHandler { id: zonaO; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: op.pulsado() }
    }

    // iconos de línea (blancos) dibujados aquí mismo
    component Dibujo: Shape {
        property string que
        property real lado: 24
        property color tinta: "white"
        width: lado; height: lado
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: tinta; strokeWidth: 2; fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            scale: Qt.size(lado / 24, lado / 24)
            PathSvg { path: ({
                "wifi": "M2 9 Q12 0 22 9 M5.5 12.5 Q12 6.5 18.5 12.5 M9 16 Q12 13.5 15 16 M12 19.5 L12 19.6",
                "cable": "M9 2 L9 6 M15 2 L15 6 M7 6 L17 6 L17 11 Q17 15 12 15 Q7 15 7 11 Z M12 15 L12 22",
                "ok": "M5 12.5 L10 17.5 L19 7"
            })[que] || "" }
        }
    }

    component Girando: Shape {
        width: 22; height: 22
        preferredRendererType: Shape.CurveRenderer
        RotationAnimation on rotation { from: 0; to: 360; duration: 1000; loops: Animation.Infinite; running: true }
        ShapePath { strokeColor: Qt.rgba(0.545, 0.36, 1, 0.22); strokeWidth: 3; fillColor: "transparent"
            PathAngleArc { centerX: 11; centerY: 11; radiusX: 9; radiusY: 9; startAngle: 0; sweepAngle: 360 } }
        ShapePath { strokeColor: c.acento; strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: 11; centerY: 11; radiusX: 9; radiusY: 9; startAngle: -90; sweepAngle: 100 } }
    }

    // línea de estado (esperando…, error…)
    component Estado: Row {
        spacing: 10
        visible: movil.estado !== ""
        width: parent ? parent.width : 400
        Girando { visible: !movil.error && movil.pagina !== "listo"; anchors.verticalCenter: parent.verticalCenter }
        T { width: parent.width - 34; text: movil.estado; color: movil.error ? c.mal : c.suave; anchors.verticalCenter: parent.verticalCenter }
    }

    component Pagina: Item {
        property string nombre
        anchors.fill: parent; anchors.margins: 36; anchors.topMargin: 30
        visible: opacity > 0
        opacity: movil.pagina === nombre ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        transform: Translate { y: movil.pagina === nombre ? 0 : 14
            Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }
    }

    // cabecera común: icono + «Paso x de 3»
    component Cabecera: Row {
        property string paso
        spacing: 12
        Image { source: movil.icono; width: 40; height: 40; smooth: true; mipmap: true }
        T { text: paso; color: c.suave; font.pixelSize: 13; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.NoWrap }
    }

    // ------------------------------------------------------------------ páginas
    Pagina { nombre: "buscando"
        Column {
            anchors.centerIn: parent; spacing: 18; width: parent.width
            Image { source: movil.icono; width: 96; height: 96; anchors.horizontalCenter: parent.horizontalCenter; smooth: true; mipmap: true
                SequentialAnimation on scale { loops: Animation.Infinite; running: movil.pagina === "buscando"
                    NumberAnimation { to: 1.06; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } } }
            Titulo { text: "Buscando " + movil.nombre + "…"; anchors.horizontalCenter: parent.horizontalCenter; horizontalAlignment: Text.AlignHCenter }
            T { text: movil.estado || "Por cable y en tu red"; color: c.suave; anchors.horizontalCenter: parent.horizontalCenter }
            Girando { anchors.horizontalCenter: parent.horizontalCenter }
        }
    }

    Pagina { nombre: "abriendo"
        Column {
            anchors.centerIn: parent; spacing: 18; width: parent.width
            Image { source: movil.icono; width: 96; height: 96; anchors.horizontalCenter: parent.horizontalCenter; smooth: true; mipmap: true }
            Titulo { text: movil.estado || "Abriendo tu móvil…"; anchors.horizontalCenter: parent.horizontalCenter }
            T { text: "Usa el ratón como si fuera tu dedo. Rueda = deslizar. Clic derecho = atrás."; color: c.suave
                width: parent.width; horizontalAlignment: Text.AlignHCenter }
        }
    }

    Pagina { nombre: "inicio"
        Column {
            width: parent.width; spacing: 16
            Image { source: movil.icono; width: 72; height: 72; smooth: true; mipmap: true }
            Titulo { text: "Tu móvil, en el PC"; width: parent.width }
            T { width: parent.width; color: c.suave; font.pixelSize: 15
                text: "Ve la pantalla de tu móvil en una ventana y úsalo con el ratón y el teclado: apps, WhatsApp, fotos… El sonido sale por el PC." }
            Item { width: 1; height: 6 }
            Opcion { icono: "wifi"; titulo: "Sin cable"; etiqueta: "Recomendado"
                texto: "Por tu red. El PC puede ir por cable al router; el móvil, por el Wi-Fi de ese router."
                onPulsado: movil.ir("wifi1") }
            Opcion { icono: "cable"; titulo: "Con cable USB"
                texto: "La máxima calidad y respuesta. Además, carga el móvil."
                onPulsado: movil.ir("usb") }
            T { width: parent.width; color: c.suave; font.pixelSize: 12
                text: "Se prepara una sola vez. Después, pulsa «Mi móvil» en el dock y se abre solo." }
        }
    }

    Pagina { nombre: "wifi1"
        Column {
            width: parent.width; spacing: 18
            Cabecera { paso: "SIN CABLE · PASO 1 DE 3" }
            Titulo { text: "Activa las opciones de desarrollador"; width: parent.width }
            T { width: parent.width; color: c.suave; text: "Solo hace falta una vez. Si ya las tienes, pasa al siguiente paso." }
            Column { width: parent.width; spacing: 14
                Paso { n: 1; texto: "En el móvil, abre <b>Ajustes</b> → <b>Acerca del teléfono</b> → <b>Información de software</b>." }
                Paso { n: 2; texto: "Toca <b>7 veces</b> seguidas «<b>Número de compilación</b>» y pon tu PIN." }
                Paso { n: 3; texto: "Verás «Modo desarrollador activado». Ahora sale <b>Opciones de desarrollador</b> al final de Ajustes." }
            }
        }
        Row { anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 10
            Boton { texto: "Atrás"; principal: false; onPulsado: movil.ir("inicio") }
            Boton { texto: "Siguiente"; onPulsado: movil.ir("wifi2") } }
    }

    Pagina { nombre: "wifi2"
        Column {
            width: parent.width; spacing: 18
            Cabecera { paso: "SIN CABLE · PASO 2 DE 3" }
            Titulo { text: "Activa la depuración inalámbrica"; width: parent.width }
            Column { width: parent.width; spacing: 14
                Paso { n: 1; texto: "Conecta el móvil al Wi-Fi de <b>tu router</b> (el mismo al que va el PC; no la red de invitados)." }
                Paso { n: 2; texto: "<b>Ajustes</b> → <b>Opciones de desarrollador</b> → <b>Depuración inalámbrica</b>." }
                Paso { n: 3; texto: "Actívala y toca <b>Permitir</b> para esta red." }
            }
        }
        Row { anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 10
            Boton { texto: "Atrás"; principal: false; onPulsado: movil.ir("wifi1") }
            Boton { texto: "Siguiente"; onPulsado: movil.ir("wifi3") } }
    }

    Pagina { nombre: "wifi3"
        Column {
            width: parent.width; spacing: 16
            Cabecera { paso: "SIN CABLE · PASO 3 DE 3" }
            Titulo { text: "Escanea este código con el móvil"; width: parent.width }
            Row {
                width: parent.width; spacing: 22
                Rectangle {
                    width: 216; height: 216; radius: 20; color: "white"
                    border.width: 1; border.color: c.borde
                    Image { anchors.fill: parent; anchors.margins: 10; source: movil.qr; sourceSize.width: 400; sourceSize.height: 400
                        smooth: false; fillMode: Image.PreserveAspectFit }
                    Girando { anchors.centerIn: parent; visible: movil.qr === "" }
                }
                Column { width: parent.width - 216 - 22; spacing: 14; anchors.verticalCenter: parent.verticalCenter
                    Paso { n: 1; texto: "En <b>Depuración inalámbrica</b>, toca «<b>Vincular dispositivo con código QR</b>»." }
                    Paso { n: 2; texto: "Apunta la cámara a este código. Se empareja solo." }
                }
            }
            Estado {}
            Enlace { destino: "codigo"; text: "¿No puedes escanearlo? Usa un código de 6 cifras" }
        }
        Row { anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 10
            Boton { texto: "Atrás"; principal: false; onPulsado: movil.ir("wifi2") } }
    }

    Pagina { nombre: "codigo"
        Column {
            width: parent.width; spacing: 18
            Cabecera { paso: "SIN CABLE · CON CÓDIGO" }
            Titulo { text: "Emparejar con un código"; width: parent.width }
            Column { width: parent.width; spacing: 14
                Paso { n: 1; texto: "En <b>Depuración inalámbrica</b>, toca «<b>Vincular dispositivo con código de vinculación</b>»." }
                Paso { n: 2; texto: "Escribe aquí las <b>6 cifras</b> que salen en el móvil." }
            }
            Rectangle {
                width: 260; height: 64; radius: 16; color: c.tarjeta; border.width: 1.5
                border.color: campo.activeFocus ? c.acento : c.borde
                TextInput {
                    id: campo; anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18
                    verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignHCenter
                    color: c.texto; font.family: c.titulo; font.pixelSize: 30; font.letterSpacing: 10
                    maximumLength: 6; inputMethodHints: Qt.ImhDigitsOnly; validator: RegularExpressionValidator { regularExpression: /[0-9]{0,6}/ }
                    focus: movil.pagina === "codigo"
                    onAccepted: movil.emparejarConCodigo(text)
                }
                T { anchors.centerIn: parent; visible: campo.text === "" && !campo.activeFocus; text: "000000"; color: c.suave; opacity: 0.35
                    font.family: c.titulo; font.pixelSize: 30; font.letterSpacing: 10 }
            }
            Estado {}
        }
        Row { anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 10
            Boton { texto: "Atrás"; principal: false; onPulsado: movil.ir("wifi3") }
            Boton { texto: "Emparejar"; onPulsado: movil.emparejarConCodigo(campo.text) } }
    }

    Pagina { nombre: "listo"
        Column {
            width: parent.width; spacing: 18
            Rectangle { width: 72; height: 72; radius: 36; color: c.ok
                Dibujo { anchors.centerIn: parent; que: "ok"; lado: 38 }
                SequentialAnimation on scale { running: movil.pagina === "listo"
                    NumberAnimation { from: 0.6; to: 1.08; duration: 260; easing.type: Easing.OutCubic }
                    NumberAnimation { to: 1; duration: 180 } } }
            Titulo { text: "¡Listo! " + movil.nombre + " ya está emparejado"; width: parent.width }
            T { width: parent.width; color: c.suave; font.pixelSize: 15
                text: "A partir de ahora pulsa <b>Mi móvil</b> en el dock y se abrirá solo, siempre que el móvil esté en tu red." }
            Rectangle {
                width: parent.width; height: truco.implicitHeight + 32; radius: 16; color: c.tarjeta; border.width: 1; border.color: c.borde
                T { id: truco; anchors.fill: parent; anchors.margins: 16; font.pixelSize: 13
                    text: "<b>Truco:</b> Android apaga la depuración inalámbrica si reinicias el móvil o cambias de Wi-Fi. " +
                          "Para encenderla con un toque: <b>Opciones de desarrollador</b> → busca «<b>ajustes rápidos</b>» → activa " +
                          "<b>Depuración inalámbrica</b>. Te sale un botón en el panel de arriba del móvil." }
            }
        }
        Row { anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 10
            Boton { texto: "Ver mi móvil"; onPulsado: movil.verMovil() } }
    }

    Pagina { nombre: "usb"
        Column {
            width: parent.width; spacing: 18
            Cabecera { paso: "CON CABLE USB" }
            Titulo { text: "Conecta el móvil con el cable"; width: parent.width }
            Column { width: parent.width; spacing: 14
                Paso { n: 1; texto: "Si no las tienes: <b>Ajustes</b> → <b>Acerca del teléfono</b> → <b>Información de software</b> → toca 7 veces «<b>Número de compilación</b>»." }
                Paso { n: 2; texto: "<b>Ajustes</b> → <b>Opciones de desarrollador</b> → activa <b>Depuración USB</b>." }
                Paso { n: 3; texto: "Conecta el cable al PC y, en el móvil, toca <b>Permitir</b> (marca «Permitir siempre desde este equipo»)." }
            }
            Estado {}
        }
        Row { anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 10
            Boton { texto: "Atrás"; principal: false; onPulsado: movil.ir("inicio") } }
    }

    Pagina { nombre: "noEncontrado"
        Column {
            width: parent.width; spacing: 16
            Image { source: movil.icono; width: 60; height: 60; smooth: true; mipmap: true; opacity: 0.7 }
            Titulo { text: "No encuentro " + movil.nombre; width: parent.width }
            T { width: parent.width; color: movil.error ? c.mal : c.suave; text: movil.error ? movil.estado : "Revisa estas tres cosas y vuelve a intentarlo:" }
            Column { width: parent.width; spacing: 14
                Paso { n: 1; texto: "En el móvil, <b>Depuración inalámbrica</b> encendida (con el botón rápido del panel de arriba, si lo añadiste)." }
                Paso { n: 2; texto: "El móvil en el Wi-Fi de <b>tu router</b>, el mismo al que va el PC (por cable vale)." }
                Paso { n: 3; texto: "Que no esté en la <b>red de invitados</b> ni con «<b>aislamiento de clientes</b>» activado en el router." }
            }
        }
        Row { anchors.bottom: parent.bottom; anchors.left: parent.left; spacing: 18
            Enlace { destino: "usb"; text: "Usar cable"; anchors.verticalCenter: parent.verticalCenter }
            Enlace { destino: "wifi2"; text: "Emparejar de nuevo"; anchors.verticalCenter: parent.verticalCenter } }
        Row { anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 10
            Boton { texto: "Reintentar"; onPulsado: movil.ir("buscando") } }
    }

    Pagina { nombre: "falta"
        Column {
            width: parent.width; spacing: 16
            Image { source: movil.icono; width: 72; height: 72; smooth: true; mipmap: true }
            Titulo { text: "Falta instalar «Mi móvil»"; width: parent.width }
            T { width: parent.width; color: c.suave
                text: "Abre una terminal en la carpeta de SO-custom y ejecuta:<br><br><font face='JetBrains Mono'>./instalar.sh --solo movil</font>" }
        }
    }
}
