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
    /** Apps que tienen ahora su aviso de música (Spotify, YouTube Music...). Si cierras la app, el aviso
     *  se va y la música sale de la isla aunque Android deje la sesión en pausa por ahí. */
    private val avisoMusica = mutableMapOf<String, String>()   // clave del aviso -> paquete

    override fun onListenerConnected() {
        Centro.app = applicationContext
        Preferencias.iniciar(this)
        val msm = getSystemService(MediaSessionManager::class.java)
        sesiones = msm
        val yo = ComponentName(this, Avisos::class.java)
        activeNotifications?.forEach { leer(it) }
        msm.addOnActiveSessionsChangedListener({ elegirSesion(it) }, yo)
        elegirSesion(msm.getActiveSessions(yo))
    }

    override fun onListenerDisconnected() {
        vigilante?.let { try { getSystemService(android.telephony.TelephonyManager::class.java).unregisterTelephonyCallback(it) } catch (_: Exception) {} }
        vigilante = null
        controlador?.unregisterCallback(cb); controlador = null
        Centro.quitar("musica")
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) = leer(sbn, nuevo = true)

    private val cogidaEn = mutableMapOf<String, Long>()
    private var vigilante: android.telephony.TelephonyCallback? = null

    /** Cuando suena / la coges / cuelgas, vuelve a leer el aviso de la llamada al momento. */
    private fun vigilarLlamadas() {
        if (vigilante != null || checkSelfPermission(android.Manifest.permission.READ_PHONE_STATE) != android.content.pm.PackageManager.PERMISSION_GRANTED) return
        try {
            val cb = object : android.telephony.TelephonyCallback(), android.telephony.TelephonyCallback.CallStateListener {
                override fun onCallStateChanged(estado: Int) {
                    activeNotifications?.filter { it.notification.category == Notification.CATEGORY_CALL }?.forEach { leer(it) }
                }
            }
            getSystemService(android.telephony.TelephonyManager::class.java).registerTelephonyCallback(mainExecutor, cb)
            vigilante = cb
        } catch (_: Exception) {}
    }

    /** true = está sonando, false = hay llamada cogida o ninguna, null = sin permiso para saberlo. */
    @Suppress("DEPRECATION")
    private fun estadoTelefono(): Boolean? {
        if (checkSelfPermission(android.Manifest.permission.READ_PHONE_STATE) != android.content.pm.PackageManager.PERMISSION_GRANTED) return null
        return try {
            val tm = getSystemService(android.telecom.TelecomManager::class.java)
            val t = getSystemService(android.telephony.TelephonyManager::class.java)
            when (t.callStateForSubscription) {
                android.telephony.TelephonyManager.CALL_STATE_RINGING -> true
                android.telephony.TelephonyManager.CALL_STATE_OFFHOOK -> false
                else -> if (tm.isInCall) false else null
            }
        } catch (_: Exception) { null }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        cogidaEn.remove(sbn.key)
        llamadaDe.remove(sbn.key)?.let { Centro.quitar(it) }
        if (avisoMusica.remove(sbn.key) != null) refrescarSesion()
    }

    private fun esMusica(n: Notification): Boolean =
        n.extras.getString(Notification.EXTRA_TEMPLATE)?.contains("MediaStyle") == true ||
            n.extras.containsKey(Notification.EXTRA_MEDIA_SESSION)

    private fun refrescarSesion() {
        val msm = sesiones ?: return
        try { elegirSesion(msm.getActiveSessions(ComponentName(this, Avisos::class.java))) } catch (_: Exception) { publicarMusica() }
    }

    // ---------------------------------------------------------------- avisos
    private fun leer(sbn: StatusBarNotification, nuevo: Boolean = false) {
        val n = sbn.notification
        val ex = n.extras
        val paquete = sbn.packageName
        if (paquete == packageName) return
        if (esMusica(n)) {   // la música va por la sesión; aquí solo apuntamos que la app sigue abierta
            val nueva = avisoMusica.put(sbn.key, paquete) == null
            if (nueva && sesiones != null) refrescarSesion()
            return
        }

        val titulo = ex.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val texto = (ex.getCharSequence(Notification.EXTRA_BIG_TEXT) ?: ex.getCharSequence(Notification.EXTRA_TEXT))?.toString().orEmpty()
        val continuo = n.flags and Notification.FLAG_ONGOING_EVENT != 0

        // Llamadas (Teléfono de Samsung o de Google)
        if (n.category == Notification.CATEGORY_CALL) return   // las llamadas ya no van en la isla (él lo pidió, 6-dic)
        if (false) {
            val tipo = ex.getInt("android.callType", 0)          // 1 entrante, 2 en curso, 3 filtrando
            val coger = pi(ex, "android.answerIntent") ?: accion(n, "responder", "contestar", "answer", "aceptar")
            val colgar = pi(ex, "android.hangUpIntent") ?: pi(ex, "android.declineIntent")
                ?: accion(n, "rechazar", "decline", "colgar", "finalizar", "end", "hang up")
            val persona = ex.getParcelable("android.callPerson", android.app.Person::class.java)?.name?.toString()
            // ¿está sonando? Lo más fiable es preguntar al teléfono (permiso «Teléfono»); si no, mirar si
            // el aviso ofrece «Responder» (una llamada ya cogida no lo ofrece). El cronómetro del aviso no vale:
            // el Teléfono de Samsung lo pone también mientras suena.
            val suena = estadoTelefono()
            val entrante = when (suena) {
                true -> true
                false -> false
                null -> tipo == 1 || (tipo == 0 && coger != null) || accion(n, "responder", "contestar", "answer") != null
            }
            val ahora = System.currentTimeMillis()
            if (entrante) cogidaEn.remove(sbn.key) else cogidaEn.getOrPut(sbn.key) { ahora }
            // empieza a contar cuando la coges (no cuando empezó a sonar)
            val desde = if (entrante) 0L else maxOf(cogidaEn[sbn.key] ?: ahora, n.`when`.takeIf { it in 1..ahora && tipo == 2 } ?: 0L)
            Centro.poner(Cosa.Llamada(
                nombre = persona ?: titulo.ifBlank { "Llamada" }, entrante = entrante,
                desde = desde,
                coger = if (entrante) coger else null, colgar = colgar, abrir = n.contentIntent ?: n.fullScreenIntent))
            llamadaDe[sbn.key] = "llamada"; return
        }

        // Temporizador y cronómetro del Reloj (Samsung o Google)
        if (paquete == "com.sec.android.app.clockpackage" || paquete == "com.google.android.deskclock") {
            Diagnostico.apuntar(sbn)
            val todo = "$titulo $texto ${ex.getCharSequence(Notification.EXTRA_SUB_TEXT) ?: ""}".lowercase()
            val nombres = n.actions?.map { it.title?.toString()?.lowercase().orEmpty() }.orEmpty()
            val esCrono = n.channelId?.contains("stopwatch", true) == true || "cronómetro" in todo || "cronometro" in todo ||
                "stopwatch" in todo || nombres.any { "vuelta" in it || "lap" in it }
            val esTempo = n.channelId?.contains("timer", true) == true || "temporizador" in todo || "timer" in todo ||
                ex.getBoolean("android.chronometerCountDown", false)
            val hayTiempo = ex.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER) || Regex("""\d+:\d\d""").containsMatchIn(todo) || n.`when` > 0
            if ((esCrono || esTempo) && hayTiempo && (continuo || esCrono || esTempo)) {
                // ¿en pausa? lo dice el texto o el botón que ofrece («Reanudar» = está parado; «Pausar» = va)
                val ofrecePausar = nombres.any { it.startsWith("paus") || it == "pause" || it == "parar" || it == "stop" }
                val ofreceSeguir = nombres.any { "reanud" in it || "continu" in it || "resume" in it || "iniciar" in it || "start" in it }
                val enPausa = "pausa" in todo || "paused" in todo || (ofreceSeguir && !ofrecePausar)
                val antes = Centro.activa("temporizador") as? Cosa.Temporizador
                val textos = listOf(Notification.EXTRA_TITLE, Notification.EXTRA_TEXT, Notification.EXTRA_SUB_TEXT, Notification.EXTRA_INFO_TEXT,
                    Notification.EXTRA_BIG_TEXT, Notification.EXTRA_TITLE_BIG, Notification.EXTRA_SUMMARY_TEXT)
                    .mapNotNull { ex.getCharSequence(it)?.toString() }.joinToString(" ")
                val ahora = System.currentTimeMillis()
                // el Reloj de Samsung pinta el tiempo en una vista propia: la abrimos y leemos su reloj
                // si el Reloj programa el final como «alarma» del sistema, de ahí sale la hora exacta a la que acaba
                val alarma = try {
                    getSystemService(android.app.AlarmManager::class.java).nextAlarmClock
                        ?.takeIf { it.showIntent?.creatorPackage == paquete && it.triggerTime > System.currentTimeMillis() && it.triggerTime - System.currentTimeMillis() < 24 * 3600_000L }
                        ?.triggerTime
                } catch (_: Exception) { null }
                Diagnostico.anotar("Alarma del sistema: " + (alarma?.let { ((it - System.currentTimeMillis()) / 1000).toString() + " s" } ?: "nada"))
                val propia = VistaReloj.leer(this, n)?.let { if (it.finMs == null && alarma != null) it.copy(finMs = alarma) else it }
                    ?: alarma?.let { VistaReloj.Lectura(it, null, null) }
                Diagnostico.anotar("Vista propia: " + (propia?.toString() ?: "nada"))
                val delTexto = tiempoEn(textos).takeIf { it > 0 } ?: propia?.textoMs ?: 0L
                val leido = delTexto.takeIf { it > 0 } ?: antes?.restante() ?: 0L
                val crono = esCrono && !ex.getBoolean("android.chronometerCountDown", false)
                // el Reloj guarda en «when» el momento de inicio (cronómetro) o de fin (temporizador)
                val base = when {
                    enPausa -> 0L
                    propia?.finMs != null && !crono -> propia.finMs
                    propia?.inicioMs != null && crono -> propia.inicioMs
                    // al reanudar, el Reloj pone «when» = ahora: seguimos desde lo que llevaba, no desde cero
                    crono && antes != null && antes.cronometro -> if (antes.enPausa) ahora - antes.restanteMs else antes.terminaEn
                    crono -> if (n.`when` in 1..ahora) n.`when` else ahora - leido
                    // cuenta atrás: «when» solo vale si el Reloj dice que es el final; si no, el tiempo del texto
                    ex.getBoolean("android.chronometerCountDown", false) && n.`when` > ahora -> n.`when`
                    delTexto > 0 -> ahora + delTexto
                    n.`when` > ahora -> n.`when`
                    antes != null && !antes.cronometro && !antes.enPausa -> antes.terminaEn
                    else -> ahora + leido
                }
                Centro.poner(Cosa.Temporizador(
                    etiqueta = if (crono) "Cronómetro" else titulo.takeIf { it.isNotBlank() && !Regex("""\d:\d""").containsMatchIn(it) } ?: "Temporizador",
                    terminaEn = base, restanteMs = leido, enPausa = enPausa,
                    pausar = accion(n, "pausa", "pause", "reanudar", "resume", "continuar", "iniciar", "start", "parar", "stop"),
                    cancelar = accion(n, "restablecer", "reset", "cancelar", "cancel", "eliminar", "descartar", "delete", "detener", "borrar"),
                    abrir = n.contentIntent, cronometro = crono,
                    sinTiempo = !crono && !enPausa && propia?.finMs == null && delTexto == 0L &&
                        !(ex.getBoolean("android.chronometerCountDown", false) && n.`when` > ahora) && n.`when` <= ahora &&
                        (antes == null || antes.sinTiempo || antes.cronometro)))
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
        // solo cuentan las apps con su aviso de música puesto (si la cierras, desaparece)
        val l = lista.orEmpty().filter { it.packageName in avisoMusica.values }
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
        if (c == null || md == null || est == null || c.packageName !in avisoMusica.values ||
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
        // portada en blanco y negro (o casi): tonos plata en vez de inventarse un color
        val conColor = listOfNotNull(p.vibrantSwatch, p.lightVibrantSwatch, p.darkVibrantSwatch, p.mutedSwatch, p.dominantSwatch)
            .filter { it.hsl[1] > 0.18f && it.hsl[2] in 0.12f..0.9f }.sortedByDescending { it.population }
        if (conColor.isEmpty()) return intArrayOf(0xFFF2F2F7.toInt(), 0xFFC4C4CC.toInt(), 0xFF9A9AA4.toInt())
        val base = (conColor.map { it.rgb } + vivos).distinct()
        return IntArray(3) { Dibujo.avivar(base[it % base.size]) }
    }

    companion object {
        fun permitido(c: Context): Boolean {
            val s = android.provider.Settings.Secure.getString(c.contentResolver, "enabled_notification_listeners").orEmpty()
            return s.contains(ComponentName(c, Avisos::class.java).flattenToString())
        }
    }
}
