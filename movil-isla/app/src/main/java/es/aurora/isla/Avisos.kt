package es.aurora.isla

import android.app.Notification
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.graphics.Bitmap
import android.graphics.drawable.Icon
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Bundle
import android.os.SystemClock
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import androidx.palette.graphics.Palette

/**
 * Escucha los avisos del móvil y la música. No guarda nada ni lo manda a ningún sitio:
 * solo lo pasa a la isla.
 */
class Avisos : NotificationListenerService() {

    private var sesiones: MediaSessionManager? = null
    private var controlador: MediaController? = null
    private val llamadaDe = mutableMapOf<String, String>()   // clave del aviso -> "llamada"/"temporizador"/"nav"

    override fun onListenerConnected() {
        Centro.app = applicationContext
        Preferencias.iniciar(this)
        val msm = getSystemService(MediaSessionManager::class.java)
        sesiones = msm
        val yo = ComponentName(this, Avisos::class.java)
        msm.addOnActiveSessionsChangedListener({ elegirSesion(it) }, yo)
        elegirSesion(msm.getActiveSessions(yo))
        activeNotifications?.forEach { leer(it) }
    }

    override fun onListenerDisconnected() {
        controlador?.unregisterCallback(cb); controlador = null
        Centro.quitar("musica")
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) = leer(sbn, nuevo = true)

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        llamadaDe.remove(sbn.key)?.let { Centro.quitar(it) }
    }

    // ---------------------------------------------------------------- avisos
    private fun leer(sbn: StatusBarNotification, nuevo: Boolean = false) {
        val n = sbn.notification
        val ex = n.extras
        val paquete = sbn.packageName
        if (paquete == packageName) return
        if (ex.getString(Notification.EXTRA_TEMPLATE)?.contains("MediaStyle") == true) return  // la música va por la sesión

        val titulo = ex.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val texto = (ex.getCharSequence(Notification.EXTRA_BIG_TEXT) ?: ex.getCharSequence(Notification.EXTRA_TEXT))?.toString().orEmpty()
        val continuo = n.flags and Notification.FLAG_ONGOING_EVENT != 0

        // Llamadas (Teléfono de Samsung o de Google)
        if (n.category == Notification.CATEGORY_CALL) {
            val tipo = ex.getInt("android.callType", 0)          // 1 entrante, 2 en curso, 3 filtrando
            val coger = pi(ex, "android.answerIntent") ?: accion(n, "responder", "contestar", "answer", "aceptar")
            val colgar = pi(ex, "android.hangUpIntent") ?: pi(ex, "android.declineIntent")
                ?: accion(n, "rechazar", "decline", "colgar", "finalizar", "end", "hang up")
            val persona = ex.getParcelable("android.callPerson", android.app.Person::class.java)?.name?.toString()
            val entrante = tipo == 1 || (tipo == 0 && coger != null && !ex.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))
            Centro.poner(Cosa.Llamada(
                nombre = persona ?: titulo.ifBlank { "Llamada" }, entrante = entrante,
                desde = if (entrante) 0 else n.`when`.takeIf { it > 0 } ?: System.currentTimeMillis(),
                coger = if (entrante) coger else null, colgar = colgar, abrir = n.contentIntent ?: n.fullScreenIntent))
            llamadaDe[sbn.key] = "llamada"; return
        }

        // Temporizador del Reloj
        if (continuo && (paquete == "com.sec.android.app.clockpackage" || paquete == "com.google.android.deskclock") &&
            (ex.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER) || Regex("""\d+:\d\d""").containsMatchIn(titulo + texto))) {
            val cuentaAtras = ex.getBoolean("android.chronometerCountDown", false)
            val enPausa = !ex.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER)
            val restante = tiempoEn(titulo + " " + texto)
            if (cuentaAtras || enPausa) {
                Centro.poner(Cosa.Temporizador(
                    etiqueta = if (titulo.contains(":")) "Temporizador" else titulo.ifBlank { "Temporizador" },
                    terminaEn = if (cuentaAtras) n.`when` else System.currentTimeMillis() + restante,
                    restanteMs = restante, enPausa = enPausa,
                    pausar = accion(n, "pausa", "pause", "reanudar", "resume", "continuar"),
                    cancelar = accion(n, "cancelar", "cancel", "eliminar", "descartar", "delete", "stop", "detener"),
                    abrir = n.contentIntent))
                llamadaDe[sbn.key] = "temporizador"; return
            }
        }

        // Navegación (Google Maps, Waze)
        if (continuo && (paquete == "com.google.android.apps.maps" || paquete == "com.waze") &&
            (n.category == Notification.CATEGORY_NAVIGATION || Regex("""\d+\s?(m|km|ft|mi)\b""").containsMatchIn(titulo))) {
            Centro.poner(Cosa.Navegacion(
                distancia = titulo, calle = texto.lineSequence().firstOrNull().orEmpty(),
                llegada = ex.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString(),
                flecha = (n.getLargeIcon() ?: n.smallIcon)?.let { icono(it) }, abrir = n.contentIntent))
            llamadaDe[sbn.key] = "nav"; return
        }

        // Mensajes: solo los nuevos, de apps de mensajería, y nunca el resumen del grupo
        if (!nuevo || continuo) return
        if (n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        val esMensaje = n.category == Notification.CATEGORY_MESSAGE || paquete in Preferencias.appsMensajes
        if (!esMensaje || titulo.isBlank()) return
        val ultimo = ex.getParcelableArray(Notification.EXTRA_MESSAGES, android.os.Parcelable::class.java)
            ?.lastOrNull()?.let { (it as? Bundle)?.getCharSequence("text")?.toString() }
        val nombreApp = try {
            packageManager.getApplicationLabel(packageManager.getApplicationInfo(paquete, 0)).toString()
        } catch (_: Exception) { paquete }
        Centro.momento(Cosa.Mensaje(
            quien = ex.getCharSequence(Notification.EXTRA_CONVERSATION_TITLE)?.toString() ?: titulo,
            texto = ultimo ?: texto, app = nombreApp, paquete = paquete,
            icono = try { packageManager.getApplicationIcon(paquete).let { Dibujo.aBitmap(it, 64) } } catch (_: Exception) { null },
            abrir = n.contentIntent,
            leido = accion(n, "marcar como leído", "leído", "mark as read", "read")), 4500)
    }

    private fun pi(ex: Bundle, clave: String): PendingIntent? =
        try { ex.getParcelable(clave, PendingIntent::class.java) } catch (_: Exception) { null }

    private fun accion(n: Notification, vararg palabras: String): PendingIntent? =
        n.actions?.firstOrNull { a -> val t = a.title?.toString()?.lowercase().orEmpty(); palabras.any { t.contains(it) } }?.actionIntent

    private fun tiempoEn(s: String): Long {
        val m = Regex("""(?:(\d+):)?(\d{1,2}):(\d\d)""").find(s) ?: return 0
        val h = m.groupValues[1].toLongOrNull() ?: 0
        return ((h * 60 + m.groupValues[2].toLong()) * 60 + m.groupValues[3].toLong()) * 1000
    }

    private fun icono(i: Icon): Bitmap? = try { i.loadDrawable(this)?.let { Dibujo.aBitmap(it, 96) } } catch (_: Exception) { null }

    // ---------------------------------------------------------------- música
    private val cb = object : MediaController.Callback() {
        override fun onMetadataChanged(metadata: MediaMetadata?) = publicarMusica()
        override fun onPlaybackStateChanged(state: PlaybackState?) = publicarMusica()
        override fun onSessionDestroyed() { controlador = null; Centro.quitar("musica") }
    }

    private fun elegirSesion(lista: List<MediaController>?) {
        val l = lista.orEmpty()
        val elegido = l.firstOrNull { it.playbackState?.state == PlaybackState.STATE_PLAYING } ?: l.firstOrNull()
        if (elegido?.sessionToken == controlador?.sessionToken) { publicarMusica(); return }
        controlador?.unregisterCallback(cb)
        controlador = elegido
        elegido?.registerCallback(cb)
        publicarMusica()
    }

    private var ultimaPortada: Bitmap? = null
    private var ultimosColores = intArrayOf(0xFFB0B0B8.toInt(), 0xFF8A8A92.toInt(), 0xFF6A6A72.toInt())

    private fun publicarMusica() {
        val c = controlador
        val md = c?.metadata
        val est = c?.playbackState
        if (c == null || md == null || est == null ||
            est.state == PlaybackState.STATE_NONE || est.state == PlaybackState.STATE_STOPPED || est.state == PlaybackState.STATE_ERROR) {
            Centro.quitar("musica"); Musica.parar(); return
        }
        val portada = md.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART) ?: md.getBitmap(MediaMetadata.METADATA_KEY_ART)
            ?: md.getBitmap(MediaMetadata.METADATA_KEY_DISPLAY_ICON)
        if (portada != null && portada !== ultimaPortada) { ultimaPortada = portada; ultimosColores = coloresDe(portada) }
        val sonando = est.state == PlaybackState.STATE_PLAYING || est.state == PlaybackState.STATE_BUFFERING
        val nombreApp = try {
            packageManager.getApplicationLabel(packageManager.getApplicationInfo(c.packageName, 0)).toString()
        } catch (_: Exception) { "" }
        val salida = c.playbackInfo?.let { if (it.playbackType == MediaController.PlaybackInfo.PLAYBACK_TYPE_REMOTE) "Otro dispositivo" else null }
        Centro.poner(Cosa.Musica(
            titulo = md.getString(MediaMetadata.METADATA_KEY_TITLE).orEmpty(),
            artista = (md.getString(MediaMetadata.METADATA_KEY_ARTIST) ?: md.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)).orEmpty(),
            app = nombreApp, portada = portada, colores = ultimosColores, sonando = sonando,
            posicionMs = est.position, duracionMs = md.getLong(MediaMetadata.METADATA_KEY_DURATION),
            actualizadoEn = if (est.lastPositionUpdateTime > 0) est.lastPositionUpdateTime else SystemClock.elapsedRealtime(),
            salida = salida))
        if (sonando) Musica.empezar(this) else Musica.parar()
        Musica.controlador = c
    }

    /** Tres colores vivos de la portada, para las ondas, la barra y el fondo. */
    private fun coloresDe(b: Bitmap): IntArray {
        val p = Palette.from(b).maximumColorCount(16).generate()
        val vivos = listOfNotNull(p.vibrantSwatch, p.lightVibrantSwatch, p.darkVibrantSwatch, p.mutedSwatch, p.lightMutedSwatch, p.dominantSwatch)
            .map { it.rgb }.distinct()
        val base = vivos.ifEmpty { listOf(0xFFB0B0B8.toInt()) }
        return IntArray(3) { Dibujo.avivar(base[it % base.size]) }
    }

    companion object {
        fun permitido(c: Context): Boolean {
            val s = android.provider.Settings.Secure.getString(c.contentResolver, "enabled_notification_listeners").orEmpty()
            return s.contains(ComponentName(c, Avisos::class.java).flattenToString())
        }
    }
}
