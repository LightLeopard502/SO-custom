package es.aurora.isla

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.net.Uri
import android.os.Bundle
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.Switch
import android.widget.TextView

/** La app «Isla»: permisos, qué sale, y botones para probar cada cosa sin esperar a que pase. */
class Ajustes : Activity() {

    private val oscuro get() = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    private val fondo get() = if (oscuro) 0xFF0F0F14.toInt() else 0xFFF2F2F6.toInt()
    private val tarjeta get() = if (oscuro) 0xFF1C1C22.toInt() else Color.WHITE
    private val tx get() = if (oscuro) Color.WHITE else 0xFF111111.toInt()
    private val gris get() = if (oscuro) 0x8CFFFFFF.toInt() else 0x80000000.toInt()
    private val d get() = resources.displayMetrics.density
    private fun dp(v: Int) = (v * d).toInt()
    private lateinit var raiz: LinearLayout

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        Preferencias.iniciar(this); Centro.app = applicationContext
        window.decorView.setBackgroundColor(fondo)
    }

    override fun onResume() { super.onResume(); pintar() }

    private fun pintar() {
        val scroll = ScrollView(this)
        raiz = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(dp(14), dp(56), dp(14), dp(40)) }
        scroll.addView(raiz)
        setContentView(scroll)

        titulo("Isla")
        val listo = IslaServicio.activo(this) && Avisos.permitido(this)
        nota(if (listo) "La isla está funcionando. Prueba cada cosa abajo, en «Probar»." else "Faltan permisos. Sigue los pasos en orden: solo hay que hacerlo una vez.")

        grupo("PASOS (UNA SOLA VEZ)")
        val g1 = caja()
        paso(g1, "1. Permitir ajustes restringidos",
            "Android bloquea los permisos 2 y 3 en apps instaladas desde un APK. En la pantalla que se abre: toca ⋮ (arriba a la derecha) › «Permitir ajustes restringidos». Si no sale el ⋮, intenta antes el paso 2 y vuelve.",
            null) { startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))) }
        paso(g1, "2. Leer los avisos", "Para mensajes, llamadas, temporizador, navegación y música.", Avisos.permitido(this)) {
            val i = Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS)
                .putExtra(Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME, ComponentName(this, Avisos::class.java).flattenToString())
            try { startActivity(i) } catch (_: Exception) { startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)) }
        }
        paso(g1, "3. Dibujar la isla encima de todo", "Accesibilidad › Aplicaciones instaladas › Isla › activar. Si sale gris, haz el paso 1.", IslaServicio.activo(this)) {
            startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
        }
        val pm = getSystemService(PowerManager::class.java)
        paso(g1, "4. Batería sin límites", "Para que One UI no la cierre. Gasta muy poco: solo dibuja cuando hay algo.", pm.isIgnoringBatteryOptimizations(packageName)) {
            @SuppressLint("BatteryLife")
            val i = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
            startActivity(i)
        }
        paso(g1, "5. Ondas al ritmo real (opcional)", "Android lo llama «micrófono», pero solo escucha el sonido que sale del móvil para ver el ritmo. No graba nada. Sin esto, las ondas se mueven igual pero sin seguir la canción.", Musica.hayPermiso(this), ultimo = false) {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 7)
        }
        paso(g1, "6. Coger y colgar desde la isla", "Permiso «Teléfono»: para saber si una llamada suena y poder cogerla o colgarla desde la isla. No lee tus llamadas ni tus contactos.", checkSelfPermission(Manifest.permission.READ_PHONE_STATE) == android.content.pm.PackageManager.PERMISSION_GRANTED && Telefono.hayPermiso(this)) {
            requestPermissions(arrayOf(Manifest.permission.READ_PHONE_STATE, Manifest.permission.ANSWER_PHONE_CALLS), 9)
        }
        paso(g1, "6b. Que la llamada no te abra la pantalla entera", "Con el móvil desbloqueado: en la pantalla que se abre busca «Mostrar llamadas mientras usas apps» (o parecido) y elige la ventana emergente pequeña. Con el móvil bloqueado Android siempre enseña la pantalla entera, como el iPhone.", null) {
            try { startActivity(Intent(android.telecom.TelecomManager.ACTION_SHOW_CALL_SETTINGS)) } catch (_: Exception) {}
        }
        paso(g1, "7. Ubicación: tiempo y calle en 3D", "Para el tiempo al tocar la isla y para que el mapa 3D de la navegación siga por dónde vas. Elige «Precisa» y «Mientras se usa la app». No sale del móvil (al tiempo solo va la zona, redondeada).", checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == android.content.pm.PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION), 8)
        }
        if (checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == android.content.pm.PackageManager.PERMISSION_GRANTED)
            paso(g1, "7b. Que el mapa 3D se mueva con otras apps abiertas", "La isla dibuja el mapa mientras usas otras apps (Google Maps incluida), y Android eso lo llama «en segundo plano». En la pantalla que se abre elige «Permitir siempre».", checkSelfPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION) == android.content.pm.PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION), 10)
            }
        paso(g1, "8. Que los mensajes no salgan dos veces", "Android no deja a otra app quitar la ventanita de WhatsApp. En la pantalla que se abre: Categorías de notificaciones › cada tipo de mensaje › apaga «Mostrar como ventana emergente». Siguen sonando y en la cortina; arriba solo sale la isla.", null) {
            val i = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, "com.whatsapp")
            try { startActivity(i) } catch (_: Exception) {}
        }
        paso(g1, "9. Quitar la pastilla de One UI junto a la hora", "Good Lock › QuickStar › Indicator Icons › apaga «Ongoing activities». Así la música sale solo en la isla.", null, ultimo = true) {
            val i = packageManager.getLaunchIntentForPackage("com.samsung.android.goodlock")
                ?: Intent(Intent.ACTION_VIEW, Uri.parse("samsungapps://ProductDetail/com.samsung.android.goodlock"))
            try { startActivity(i) } catch (_: Exception) {}
        }

        grupo("PROBAR")
        val g2 = caja()
        val fila1 = filaBotones(g2)
        prueba(fila1, "Música") { Pruebas.musica(this, 0) }
        prueba(fila1, "Otra canción") { Pruebas.musica(this, 1) }
        prueba(fila1, "Te llaman") { Pruebas.entrante(this) }
        val fila2 = filaBotones(g2)
        prueba(fila2, "Temporizador") { Pruebas.temporizador() }
        prueba(fila2, "Mensaje") { Pruebas.mensaje() }
        prueba(fila2, "Navegación") { Pruebas.navegacion() }
        val fila3 = filaBotones(g2)
        prueba(fila3, "Cargando") { Centro.momento(Cosa.Carga(82, true), 3200) }
        prueba(fila3, "Silencio") { Centro.momento(Cosa.Sonido(AudioManager.RINGER_MODE_SILENT), 2200) }
        prueba(fila3, "Quitar todo") { Pruebas.quitar() }
        val fila4 = filaBotones(g2)
        prueba(fila4, "Cronómetro") { Pruebas.cronometro() }
        prueba(fila4, "Tocar la isla") { Pruebas.quitar(); IslaServicio.instancia?.abrirInfo() }
        prueba(fila4, "Datos del Reloj") { verReloj() }
        nota2(g2, "Con «Música» y «Temporizador» a la vez verás la gota. Toca la isla para abrirla y desliza hacia arriba para cerrarla; hacia abajo baja la cortina. Mantén pulsado un mensaje para ver los botones. Si el temporizador del Reloj no sale bien, pulsa «Datos del Reloj» y mándame una captura.")

        grupo("QUÉ SALE EN LA ISLA")
        val g3 = caja()
        Preferencias.opciones.forEachIndexed { i, (clave, nombre) ->
            interruptor(g3, nombre, Preferencias.activo(clave), i == Preferencias.opciones.lastIndex) { Preferencias.poner(clave, it); if (!it) Centro.quitar(clave) }
        }

        grupo("ASPECTO")
        val g4 = caja()
        interruptor(g4, "Isla siempre visible (como en el PC)", Preferencias.siempreVisible, false) { Preferencias.siempreVisible = it; Centro.refrescar() }
        interruptor(g4, "Al tocarla: hora, fecha, tiempo y batería", Preferencias.tiempoEnIsla, false) { Preferencias.tiempoEnIsla = it }
        interruptor(g4, "Pausar y quitar el temporizador desde la isla (abre el Reloj un momento y pulsa por ti)", Preferencias.pulsarEnReloj, false) { Preferencias.pulsarEnReloj = it }
        interruptor(g4, "Onda de cristal en la música", Preferencias.ondaCristal, false) { Preferencias.ondaCristal = it }
        interruptor(g4, "Esconder en juegos y vídeos a pantalla completa", Preferencias.esconderEnPantallaCompleta, true) { Preferencias.esconderEnPantallaCompleta = it }

        val pie = TextView(this).apply {
            text = "Sin anuncios, sin pagos y sin cuentas. Nada sale de tu móvil."
            setTextColor(gris); textSize = 12.5f; gravity = Gravity.CENTER; setPadding(0, dp(24), 0, 0)
        }
        raiz.addView(pie)
    }

    // ---------------------------------------------------------------- piezas
    private fun titulo(s: String) = raiz.addView(TextView(this).apply {
        text = s; setTextColor(tx); textSize = 32f; typeface = Typeface.create("sans-serif", Typeface.BOLD); setPadding(dp(14), 0, 0, dp(6))
    })
    private fun nota(s: String) = raiz.addView(TextView(this).apply { text = s; setTextColor(gris); textSize = 14f; setPadding(dp(14), 0, dp(14), dp(4)) })
    private fun grupo(s: String) = raiz.addView(TextView(this).apply {
        text = s; setTextColor(gris); textSize = 12.5f; typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL); setPadding(dp(16), dp(22), 0, dp(8))
    })
    private fun caja(): LinearLayout {
        val l = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable().apply { setColor(tarjeta); cornerRadius = 20 * d }
            clipToOutline = true
        }
        raiz.addView(l); return l
    }
    private fun separador(g: LinearLayout) = g.addView(View(this).apply {
        setBackgroundColor(if (oscuro) 0x12FFFFFF else 0x0F000000)
        layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 1).apply { leftMargin = dp(16) }
    })
    private fun paso(g: LinearLayout, t: String, s: String, hecho: Boolean?, ultimo: Boolean = false, accion: () -> Unit) {
        val fila = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL; setPadding(dp(16), dp(13), dp(16), dp(13)); setOnClickListener { accion() } }
        val col = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        col.addView(TextView(this).apply { text = t; setTextColor(tx); textSize = 15.5f })
        col.addView(TextView(this).apply { text = s; setTextColor(gris); textSize = 12.5f; setPadding(0, dp(2), 0, 0) })
        fila.addView(col, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        fila.addView(TextView(this).apply {
            text = when (hecho) { true -> "✓"; false -> "Abrir"; null -> "›" }
            setTextColor(if (hecho == true) 0xFF30D158.toInt() else gris); textSize = if (hecho == true) 18f else 14f; setPadding(dp(12), 0, 0, 0)
        })
        g.addView(fila); if (!ultimo) separador(g)
    }
    private fun interruptor(g: LinearLayout, t: String, on: Boolean, ultimo: Boolean, cambio: (Boolean) -> Unit) {
        val fila = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL; setPadding(dp(16), dp(10), dp(12), dp(10)) }
        fila.addView(TextView(this).apply { text = t; setTextColor(tx); textSize = 15f }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        @Suppress("DEPRECATION")
        fila.addView(Switch(this).apply { isChecked = on; setOnCheckedChangeListener { _, v -> cambio(v) } })
        g.addView(fila); if (!ultimo) separador(g)
    }
    private fun filaBotones(g: LinearLayout): LinearLayout {
        val f = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; setPadding(dp(10), dp(8), dp(10), 0) }
        g.addView(f); return f
    }
    private fun prueba(f: LinearLayout, t: String, accion: () -> Unit) {
        val b = Button(this).apply {
            text = t; isAllCaps = false; textSize = 13f; setTextColor(tx)
            minWidth = 0; minimumWidth = 0; minHeight = 0; minimumHeight = 0
            setPadding(dp(2), 0, dp(2), 0); maxLines = 1; stateListAnimator = null
            background = GradientDrawable().apply { setColor(if (oscuro) 0x1FFFFFFF else 0x0F000000); cornerRadius = 17 * d }
            setOnClickListener {
                if (!IslaServicio.activo(this@Ajustes)) { nota("Primero activa el paso 3."); return@setOnClickListener }
                accion()
            }
        }
        f.addView(b, LinearLayout.LayoutParams(0, dp(38), 1f).apply { setMargins(dp(4), 0, dp(4), 0) })
    }
    private fun verReloj() {
        android.app.AlertDialog.Builder(this)
            .setTitle("Último aviso del Reloj")
            .setMessage(Diagnostico.reloj)
            .setPositiveButton("Copiar") { _, _ ->
                getSystemService(android.content.ClipboardManager::class.java)
                    .setPrimaryClip(android.content.ClipData.newPlainText("Reloj", Diagnostico.reloj))
            }
            .setNegativeButton("Cerrar", null).show()
    }
    private fun nota2(g: LinearLayout, s: String) = g.addView(TextView(this).apply { text = s; setTextColor(gris); textSize = 12.5f; setPadding(dp(16), dp(10), dp(16), dp(14)) })
}

/** Datos de prueba: para ver cada cosa sin esperar a que pase de verdad. */
object Pruebas {
    private val CANCIONES = listOf(
        Triple("Luz de enero", "Marea Norte", intArrayOf(0xFFFFB057.toInt(), 0xFFFF5F7E.toInt(), 0xFFA26BFF.toInt())),
        Triple("Mar de fondo", "Costa Azul", intArrayOf(0xFF3FF0D0.toInt(), 0xFF38A2FF.toInt(), 0xFF6D6BFF.toInt())),
    )
    private fun portada(cols: IntArray): Bitmap {
        val b = Bitmap.createBitmap(160, 160, Bitmap.Config.ARGB_8888)
        val c = Canvas(b); val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.shader = LinearGradient(0f, 0f, 160f, 160f, cols, null, Shader.TileMode.CLAMP); c.drawRect(0f, 0f, 160f, 160f, p)
        p.shader = null; p.color = 0x55FFFFFF; c.drawCircle(112f, 46f, 40f, p)
        return b
    }
    fun musica(ctx: Context, i: Int) {
        val (t, a, cols) = CANCIONES[i]
        Musica.controlador = null
        Centro.poner(Cosa.Musica(t, a, "Spotify", portada(cols), cols, true, 70_000, 214_000, SystemClock.elapsedRealtime(), "Galaxy Buds"))
        Musica.empezar(ctx)
    }
    fun entrante(ctx: Context) {
        val coger = PendingIntent.getBroadcast(ctx, 1, Intent(ctx, Receptor::class.java).setAction("coger"), PendingIntent.FLAG_IMMUTABLE)
        val colgar = PendingIntent.getBroadcast(ctx, 2, Intent(ctx, Receptor::class.java).setAction("colgar"), PendingIntent.FLAG_IMMUTABLE)
        Centro.poner(Cosa.Llamada("Mamá", true, 0, coger, colgar, null))
    }
    fun temporizador() = Centro.poner(Cosa.Temporizador("Temporizador · pasta", System.currentTimeMillis() + 5 * 60_000, 0, false, null, null, null))
    fun mensaje() = Centro.momento(Cosa.Mensaje("Laura", "¿Te viene bien a las 6 para lo de la web? Te paso el logo luego", "WhatsApp", "com.whatsapp", null, null, null), 4500)
    fun cronometro() = Centro.poner(Cosa.Temporizador("Cronómetro", System.currentTimeMillis() - 41_000, 0, false, null, null, null, cronometro = true))
    fun navegacion() = Centro.poner(Cosa.Navegacion("400 m", "Calle de Alcalá", "Llegada 13:52", null, null))
    fun quitar() { listOf("musica", "llamada", "temporizador", "nav").forEach { Centro.quitar(it) }; Centro.cerrarMomento(); Musica.parar() }

    class Receptor : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            val colgar = PendingIntent.getBroadcast(c, 2, Intent(c, Receptor::class.java).setAction("colgar"), PendingIntent.FLAG_IMMUTABLE)
            when (i.action) {
                "coger" -> Centro.poner(Cosa.Llamada("Mamá", false, System.currentTimeMillis(), null, colgar, null))
                "colgar" -> Centro.quitar("llamada")
            }
        }
    }
}
