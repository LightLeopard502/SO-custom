"""Colocar ventanas desde la isla. Al arrastrar una ventana hacia arriba, KWin (script «aurora_colocar»)
avisa por D-Bus y la isla se abre con los repartos; mientras se arrastra, dice qué hueco hay bajo el
ratón. Todo lo decide KWin: aquí solo se dibuja."""
import sys
import time


def arrancar(app, isla):
    from PyQt6.QtCore import QObject, QTimer, pyqtClassInfo, pyqtSlot
    from PyQt6.QtDBus import QDBusConnection

    @pyqtClassInfo("D-Bus Interface", "org.aurora.Isla")
    class Servicio(QObject):
        @pyqtSlot(str)
        def Colocar(self, que):  # noqa: N802 (nombre D-Bus)
            partes = que.split()
            if not partes:
                return
            if partes[0] == "abre":
                poner({"activo": True, "zona": ""})
            elif partes[0] == "zona":
                poner({"activo": True, "zona": "".join(partes[1:3])})
            else:
                poner({})

    def poner(estado):
        isla.colocar_visto = time.time()
        if estado != isla._colocar:
            isla._colocar = estado
            isla.cambio.emit()
            isla._decidir()

    bus = QDBusConnection.sessionBus()
    servicio = Servicio(app)
    if not bus.registerService("org.aurora.Isla") or not bus.registerObject(
            "/Isla", servicio, QDBusConnection.RegisterOption.ExportAllSlots):
        print("Colocar ventanas: no se pudo registrar org.aurora.Isla", file=sys.stderr)
        return
    # por si KWin se reiniciara a mitad de un arrastre: la isla no se queda abierta
    QTimer(app, interval=5000, timeout=lambda: (
        isla._colocar and time.time() - isla.colocar_visto > 20 and poner({}))).start()
