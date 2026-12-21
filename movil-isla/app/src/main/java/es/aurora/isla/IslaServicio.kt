package es.aurora.isla

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.PixelFormat
import android.graphics.RectF
import android.media.AudioManager
import android.os.BatteryManager
import android.view.Gravity
import android.view.WindowInsets
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent

/**
 * Servicio de accesibilidad: solo sirve para poder dibujar la isla encima de todo (también de la
 * barra de arriba). No lee la pantalla (canRetrieveWindowContent=false).
 */
class IslaServicio : AccessibilityService() {

    private lateinit var wm: WindowManager
    private var vista: IslaVista? = null
    private var raiz: android.widget.FrameLayout? = null
    private var mapa: Mapa3D? = null
    private var lp: WindowManager.LayoutParams? = null
    private val oyente: () -> Unit = { vista?.recalcular() }

    override fun onServiceConnected() {
        instancia = this
        Centro.app = applicationContext
        Preferencias.iniciar(this)
        wm = getSystemService(WindowManager::class.java)
        crearVista()
        Centro.escuchar(oyente)
        registerReceiver(sistema, IntentFilter().apply {
            addAction(Intent.ACTION_POWER_CONNECTED)
            addAction(AudioManager.RINGER_MODE_CHANGED_ACTION)
            addAction(Intent.ACTION_CONFIGURATION_CHANGED)
        })
    }

    private fun crearVista() {
        val v = IslaVista(this) { zona, tocable -> moverVentana(zona, tocable) }
        val p = WindowManager.LayoutParams(
            1, 1,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
            PixelFormat.TRANSLUCENT)
        p.gravity = Gravity.TOP or Gravity.START
        p.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        p.fitInsetsTypes = 0
        p.title = "Isla"
        val fl = android.widget.FrameLayout(this)
        fl.addView(v, android.widget.FrameLayout.LayoutParams(-1, -1))
        val m = Mapa3D(this)
        fl.addView(m, android.widget.FrameLayout.LayoutParams(1, 1))
        v.alMapa = { r, a, rad -> m.colocar(r, a, rad) }
        vista = v; lp = p; raiz = fl; mapa = m
        // pantalla completa: si la barra de arriba se esconde (vídeos, juegos), la isla también
        // (solo si alguna vez la hemos visto visible: así, si One UI no nos cuenta nada, la isla nunca se esconde por error)
        v.setOnApplyWindowInsetsListener { _, ins ->
            val visible = ins.isVisible(WindowInsets.Type.statusBars())
            if (visible) barraVista = true
            v.escondida = Preferencias.esconderEnPantallaCompleta && barraVista && !visible
            ins
        }
        wm.addView(fl, p)
        colocarCamara()
        v.recalcular()
    }

    /** Busca el agujero de la cámara en la pantalla real. */
    private fun colocarCamara() {
        val v = vista ?: return
        val met = wm.currentWindowMetrics
        val ancho = met.bounds.width().toFloat()
        val d = resources.displayMetrics.density
        val rec = met.windowInsets.displayCutout?.boundingRectTop
        if (rec != null && !rec.isEmpty) {
            v.ponerCamara(rec.exactCenterX(), rec.exactCenterY(), minOf(rec.width(), rec.height()) / 2f)
        } else v.ponerCamara(ancho / 2, 19f * d, 5.5f * d)
        anchoPantalla = ancho; v.anchoPantalla = ancho
    }
    private var anchoPantalla = 0f
    fun abrirInfo() { vista?.let { it.abierta = true; Centro.refrescar() } }
    private var barraVista = false

    private fun moverVentana(z: RectF, tocable: Boolean) {
        val v = vista ?: return; val p = lp ?: return
        val x = z.left.toInt().coerceAtLeast(0)
        val r = z.right.toInt().coerceAtMost(if (anchoPantalla > 0) anchoPantalla.toInt() else z.right.toInt())
        p.x = x; p.y = 0
        p.width = (r - x).coerceAtLeast(1); p.height = z.bottom.toInt().coerceAtLeast(1)
        p.flags = if (tocable) p.flags and WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE.inv()
                  else p.flags or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
        try { wm.updateViewLayout(raiz ?: v, p) } catch (_: Exception) {}
        v.ponerOrigenVentana(p.x.toFloat(), 0f)
    }

    private val sistema = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            when (i.action) {
                Intent.ACTION_POWER_CONNECTED -> {
                    val bm = getSystemService(BatteryManager::class.java)
                    val pct = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                    val corriente = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_NOW)
                    Centro.momento(Cosa.Carga(pct, kotlin.math.abs(corriente) > 2_000_000), 3200)
                }
                AudioManager.RINGER_MODE_CHANGED_ACTION -> {
                    val modo = i.getIntExtra(AudioManager.EXTRA_RINGER_MODE, AudioManager.RINGER_MODE_NORMAL)
                    if (!primeraVez) Centro.momento(Cosa.Sonido(modo), 2200)
                    primeraVez = false
                }
                Intent.ACTION_CONFIGURATION_CHANGED -> colocarCamara()
            }
        }
    }
    private var primeraVez = true  // el aviso de modo de sonido llega nada más registrarse: ese no se enseña

    // ------------------------------------------------------------------ pulsar en el Reloj
    // El Reloj de Samsung no da botones a otras apps: la isla lo abre, pulsa el botón y vuelve atrás.
    // Solo mira la pantalla del Reloj y solo justo después de que tú toques pausar o quitar en la isla.
    private var buscar: List<String>? = null
    private var buscarHasta = 0L
    private val relojes = setOf("com.sec.android.app.clockpackage", "com.google.android.deskclock")

    fun pulsarEnReloj(palabras: List<String>, abrir: android.app.PendingIntent?) {
        if (Preferencias.pulsarEnReloj) buscar = palabras; buscarHasta = android.os.SystemClock.uptimeMillis() + 3500
        val i = abrir
        if (i != null) try {
            val op = android.app.ActivityOptions.makeBasic()
            if (android.os.Build.VERSION.SDK_INT >= 34)
                op.setPendingIntentBackgroundActivityStartMode(android.app.ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED)
            i.send(this, 0, null, null, null, null, op.toBundle())
        } catch (_: Exception) {}
        else packageManager.getLaunchIntentForPackage("com.sec.android.app.clockpackage")?.let {
            try { startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } catch (_: Exception) {}
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val palabras = buscar ?: return
        if (android.os.SystemClock.uptimeMillis() > buscarHasta) { buscar = null; return }
        if (event?.packageName?.toString() !in relojes) return
        val raiz = rootInActiveWindow ?: return
        for (p in palabras) {
            val nodo = raiz.findAccessibilityNodeInfosByText(p).firstOrNull { it.text?.toString()?.trim().equals(p, true) || it.contentDescription?.toString()?.trim().equals(p, true) }
                ?: continue
            var n: android.view.accessibility.AccessibilityNodeInfo? = nodo
            while (n != null && !n.isClickable) n = n.parent
            if (n?.performAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_CLICK) == true) {
                buscar = null
                vista?.postDelayed({ performGlobalAction(GLOBAL_ACTION_BACK) }, 350)
                return
            }
        }
    }
    override fun onInterrupt() {}

    override fun onDestroy() {
        Centro.dejar(oyente)
        try { unregisterReceiver(sistema) } catch (_: Exception) {}
        mapa?.cerrar()
        raiz?.let { try { wm.removeView(it) } catch (_: Exception) {} }
        vista = null; instancia = null
        super.onDestroy()
    }

    companion object {
        var instancia: IslaServicio? = null
        fun activo(c: Context): Boolean {
            val s = android.provider.Settings.Secure.getString(c.contentResolver, android.provider.Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES).orEmpty()
            return s.contains(c.packageName + "/") && s.contains("IslaServicio")
        }
    }
}
