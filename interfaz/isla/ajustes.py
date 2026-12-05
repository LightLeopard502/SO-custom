"""Ventanas sencillas para elegir qué enseña la isla y para conectar Google Calendar.

  aurora-isla ajustes      casillas para encender/apagar cada cosa, tu ciudad y otras ciudades
  aurora-isla calendario   asistente de 3 pasos para conectar tu Google Calendar
"""
import subprocess
import sys
import urllib.request
from pathlib import Path

CONF = Path.home() / ".config" / "aurora" / "isla.conf"
WA_INICIO = Path.home() / ".config" / "autostart" / "aurora-whatsapp.desktop"
WA_APP = Path("/usr/local/share/applications/aurora-whatsapp.desktop")

OPCIONES = [
    ("MOSTRAR_SIEMPRE", "Isla siempre visible (aunque no pase nada)"),
    ("MUSICA", "Música de Spotify (solo con Spotify abierto)"),
    ("ONDAS", "Ondas de cristal al ritmo de la música"),
    ("VOLUMEN", "Volumen y brillo al cambiarlos (arriba a la derecha)"),
    ("WHATSAPP", "Mensajes de WhatsApp"),
    ("LLAMADAS", "Llamadas: de WhatsApp y las que entran en tu móvil"),
    ("SMS", "SMS y códigos de verificación de tu móvil"),
    ("IA", "Auraxia pensando y su respuesta (con botón Copiar)"),
    ("DESCARGAS", "Descargas del navegador"),
    ("TAREAS", "Tareas largas: git push, instalaciones, Docker..."),
    ("GPU", "Trabajos largos en la gráfica (Ollama, PyTorch...)"),
    ("FOCO", "Temporizador Foco"),
    ("PRIVACIDAD", "Puntitos de micro, cámara y grabación de pantalla"),
    ("CAPTURAS", "Capturas de pantalla con Abrir / Copiar"),
    ("PORTAPAPELES", "«Copiado» al copiar algo (también lo que copias en el móvil)"),
    ("BATERIA", "Batería baja y cargando (portátiles)"),
    ("BLUETOOTH", "Auriculares Bluetooth al conectarse"),
    ("SERVIDORES", "Tu VPS y n8n si se caen (cuando lo añadas en el widget Servidores)"),
    ("CLIMA", "Tiempo y hora de otras ciudades (al pasar el ratón)"),
    ("RESUMEN", "Resumen del día por la mañana (tiempo, calendario y tareas)"),
    ("RESUMEN_NOCHE", "Repaso de mañana por la noche (a partir de las 21:00)"),
    ("RESUMEN_FRASE", "Consejo de Auraxia en el resumen (IA de tu PC)"),
]


def leer():
    conf = {}
    try:
        for l in CONF.read_text().splitlines():
            if "=" in l and not l.lstrip().startswith("#"):
                k, v = l.split("=", 1)
                conf[k.strip()] = v.strip()
    except FileNotFoundError:
        pass
    return conf


def guardar(cambios):
    lineas = CONF.read_text().splitlines() if CONF.exists() else ["# Isla dinámica de Aurora"]
    hechos = set()
    for i, l in enumerate(lineas):
        if "=" in l and not l.lstrip().startswith("#"):
            k = l.split("=", 1)[0].strip()
            if k in cambios:
                lineas[i] = f"{k}={cambios[k]}"
                hechos.add(k)
    for k, v in cambios.items():
        if k not in hechos:
            lineas.append(f"{k}={v}")
    CONF.parent.mkdir(parents=True, exist_ok=True)
    CONF.write_text("\n".join(lineas) + "\n")
    subprocess.Popen(["aurora-isla", "reiniciar"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main(que):
    from PyQt6.QtCore import Qt
    from PyQt6.QtWidgets import (QApplication, QCheckBox, QDialog, QDialogButtonBox, QFormLayout, QLabel,
                                 QLineEdit, QMessageBox, QPushButton, QVBoxLayout, QWidget)
    app = QApplication(sys.argv)
    app.setApplicationName("Isla de Aurora")
    app.setDesktopFileName("aurora-isla")
    conf = leer()

    if que == "calendario":
        d = QDialog()
        d.setWindowTitle("Conectar Google Calendar")
        d.setMinimumWidth(560)
        v = QVBoxLayout(d)
        guia = QLabel(
            "<h3>Avisos de tus eventos en la isla</h3>"
            "<p>La isla te avisa <b>5 minutos antes</b> de cada evento, con un botón para "
            "<b>unirte</b> a la reunión (Meet, Zoom o Teams).</p>"
            "<ol>"
            "<li>Pulsa <b>Abrir Google Calendar</b> e inicia sesión.</li>"
            "<li>En tu calendario: <b>⋮ → Configuración y uso compartido → Integrar el calendario</b>.</li>"
            "<li>Copia la <b>Dirección secreta en formato iCal</b> y pégala aquí abajo.</li>"
            "</ol>"
            "<p style='color:gray'>Esa dirección es privada: queda solo en este equipo "
            "(~/.config/aurora/isla.conf). Si algún día la compartes por error, puedes cambiarla en Google.</p>")
        guia.setWordWrap(True)
        guia.setTextFormat(Qt.TextFormat.RichText)
        guia.setOpenExternalLinks(True)
        v.addWidget(guia)
        abrir = QPushButton("Abrir Google Calendar")
        abrir.clicked.connect(lambda: subprocess.Popen(["xdg-open", "https://calendar.google.com/calendar/r/settings"]))
        v.addWidget(abrir)
        campo = QLineEdit(conf.get("CALENDARIO_URL", ""))
        campo.setPlaceholderText("https://calendar.google.com/calendar/ical/.../basic.ics")
        v.addWidget(campo)
        botones = QDialogButtonBox()
        quitar = botones.addButton("Desconectar", QDialogButtonBox.ButtonRole.DestructiveRole)
        botones.addButton("Guardar", QDialogButtonBox.ButtonRole.AcceptRole)
        botones.addButton("Cancelar", QDialogButtonBox.ButtonRole.RejectRole)
        v.addWidget(botones)

        def guardar_url():
            url = campo.text().strip()
            if not url.startswith("https://") or ".ics" not in url:
                QMessageBox.warning(d, "Dirección no válida",
                                    "Pega la «Dirección secreta en formato iCal» (empieza por https:// y acaba en .ics).")
                return
            try:
                with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Aurora"}), timeout=15) as r:
                    ok = b"BEGIN:VCALENDAR" in r.read(4096)
            except Exception:
                ok = False
            if not ok:
                QMessageBox.warning(d, "No se pudo leer", "No he podido leer el calendario con esa dirección. "
                                    "Comprueba que la has copiado entera y que tienes Internet.")
                return
            guardar({"CALENDARIO_URL": url})
            QMessageBox.information(d, "Listo", "Calendario conectado. La isla te avisará 5 minutos antes de cada evento.")
            d.accept()

        def desconectar():
            guardar({"CALENDARIO_URL": ""})
            d.accept()

        botones.accepted.connect(guardar_url)
        botones.rejected.connect(d.reject)
        quitar.clicked.connect(desconectar)
        d.show()
        return app.exec()

    # ajustes generales
    d = QDialog()
    d.setWindowTitle("Isla dinámica: qué enseñar")
    v = QVBoxLayout(d)
    v.addWidget(QLabel("<h3>¿Qué quieres ver en la isla?</h3>"))
    casillas = {}
    for k, texto in OPCIONES:
        c = QCheckBox(texto)
        c.setChecked(conf.get(k, "0" if k == "RESUMEN_NOCHE" else "1") != "0")
        casillas[k] = c
        v.addWidget(c)
    wa = QCheckBox("Abrir WhatsApp al encender el PC (para que lleguen sus avisos sin abrirlo tú)")
    wa.setChecked(WA_INICIO.exists())
    wa.setEnabled(WA_APP.exists())
    v.addWidget(wa)
    formulario = QWidget()
    f = QFormLayout(formulario)
    ciudad = QLineEdit(conf.get("CIUDAD", ""))
    ciudad.setPlaceholderText("Automática (según tu zona horaria)")
    f.addRow("Tu ciudad (tiempo):", ciudad)
    ciudades = QLineEdit(conf.get("CIUDADES", ""))
    ciudades.setPlaceholderText("Nueva York=America/New_York,Tokio=Asia/Tokyo")
    f.addRow("Otras ciudades:", ciudades)
    v.addWidget(formulario)
    cal = QPushButton("Google Calendar: " + ("conectado ✓ (cambiar)" if conf.get("CALENDARIO_URL") else "conectar…"))
    cal.clicked.connect(lambda: subprocess.Popen(["aurora-isla", "calendario"]))
    v.addWidget(cal)
    botones = QDialogButtonBox(QDialogButtonBox.StandardButton.Save | QDialogButtonBox.StandardButton.Cancel)
    v.addWidget(botones)

    def aceptar():
        cambios = {k: "1" if c.isChecked() else "0" for k, c in casillas.items()}
        cambios["CIUDAD"] = ciudad.text().strip()
        cambios["CIUDADES"] = ciudades.text().strip()
        guardar(cambios)
        try:
            if wa.isChecked() and WA_APP.exists():
                WA_INICIO.parent.mkdir(parents=True, exist_ok=True)
                WA_INICIO.write_text(WA_APP.read_text())
            elif not wa.isChecked():
                WA_INICIO.unlink(missing_ok=True)
        except OSError:
            pass
        d.accept()

    botones.accepted.connect(aceptar)
    botones.rejected.connect(d.reject)
    d.show()
    return app.exec()
