package es.aurora.isla

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.media.AudioManager
import android.os.SystemClock
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import android.view.Choreographer
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow

/**
 * La isla: se dibuja entera a mano (forma negra, contenido, gota y onda de cristal) para que
 * vaya fluida y gaste poco. Las medidas son las de las maquetas, en dp.
 */
@SuppressLint("ViewConstructor")
class IslaVista(ctx: Context, private val alCambiarZona: (RectF, Boolean) -> Unit) : View(ctx), Choreographer.FrameCallback {

    private val d = resources.displayMetrics.density
    private fun dp(v: Float) = v * d

    // ---- cámara (la pone el servicio con el recorte real de la pantalla)
    var camX = 0f; var camY = 0f; var camR = 0f
    var anchoPantalla = 0f
    fun ponerCamara(x: Float, y: Float, r: Float) { camX = x; camY = y; camR = r; if (!iniciado) reposo(); invalidate() }

    // ---- muelles de la forma principal
    private val mW = Muelle(0f); private val mH = Muelle(0f); private val mR = Muelle(0f); private val mTop = Muelle(0f)
    // ---- gota
    private val mGx = Muelle(0f, 0.9f, 0.78f); private val mGs = Muelle(0f, 0.7f, 0.8f)
    private var iniciado = false

    // ---- qué se ve
    private data class Vista(val clave: String, val cosa: Cosa?, val grande: Boolean)
    private var actual = Vista("reposo", null, false)
    private var anterior: Vista? = null
    private var cambioEn = 0L          // uptime del cambio de contenido
    private var pendiente: Vista? = null
    private var pendienteEn = 0L
    private var gota: Cosa? = null
    var abierta = false                // el usuario la ha abierto tocando
    private var botonesMensaje = false
    var escondida = false              // pantalla completa
        set(v) { if (field != v) { field = v; recalcular() } }

    private val H = 30f  // alto de la isla pequeña (dp)

    init {
        setLayerType(LAYER_TYPE_HARDWARE, null)
        isHapticFeedbackEnabled = true
    }

    private fun reposo() {
        iniciado = true
        val s = camR * 2
        mW.saltar(s); mH.saltar(s); mR.saltar(camR); mTop.saltar(camY - camR)
    }

    // ------------------------------------------------------------------ decidir
    fun recalcular() {
        val (principal, segunda) = Centro.principalYGota()
        val momento = Centro.momento
        var v: Vista = when {
            escondida -> Vista("reposo", null, false)
            principal is Cosa.Llamada && principal.entrante -> Vista("entrante", principal, true)
            momento is Cosa.Mensaje -> Vista(if (botonesMensaje) "mensajeB" else "mensaje", momento, true)
            momento is Cosa.Carga -> Vista("carga", momento, false)
            momento is Cosa.Sonido -> Vista("sonido", momento, false)
            principal != null -> Vista(principal.clave + if (abierta) "G" else "", principal, abierta)
            Preferencias.siempreVisible && abierta && Preferencias.tiempoEnIsla -> Vista("infoG", null, true)
            Preferencias.siempreVisible -> Vista("isla", null, false)
            else -> Vista("reposo", null, false)
        }
        if (principal == null && !Preferencias.siempreVisible) abierta = false
        if (v.clave == "reposo" || v.clave == "isla") { abierta = false; botonesMensaje = false }
        if (v.clave == "infoG") { Tiempo.actualizar(context); removeCallbacks(cerrarInfo); postDelayed(cerrarInfo, 7000) }
        gota = if (!escondida && !v.grande && v.clave != "reposo" && momento == null) segunda else if (!escondida && momento != null && !v.grande) principal else null
        if (gota != null && (gota as Cosa).clave == v.cosa?.clave) gota = segunda

        val familiaNueva = v.clave.removeSuffix("G").removeSuffix("B")
        val familiaVieja = actual.clave.removeSuffix("G").removeSuffix("B")
        if (v.clave == actual.clave) { actual = v; invalidar(); return }   // mismo contenido con datos nuevos
        // Como el iPhone: entre dos cosas distintas, primero se recoge en una pastilla y luego se abre.
        val quieta = setOf("reposo", "isla", "infoG")
        if (familiaNueva != familiaVieja && actual.clave !in quieta && v.clave !in quieta && pendiente == null) {
            pendiente = v; pendienteEn = SystemClock.uptimeMillis()
            cambiar(Vista("pastilla", null, false))
        } else if (pendiente != null) {
            pendiente = v
        } else cambiar(v)
        invalidar()
    }

    private fun cambiar(v: Vista) {
        anterior = actual; actual = v; cambioEn = SystemClock.uptimeMillis()
        val (w, h, r) = medidas(v)
        if (v.clave == "reposo") { mW.ir(camR * 2); mH.ir(camR * 2); mR.ir(camR); mTop.ir(camY - camR) }
        else { mW.ir(w); mH.ir(h); mR.ir(r); mTop.ir(camY - dp(H) / 2) }
        // al cerrarse va un poco más firme; al abrirse, con el rebote del iPhone
        val cerrando = v.clave == "reposo" || v.clave == "pastilla" || v.clave == "isla"
        for (m in listOf(mW, mH, mR, mTop)) { m.respuesta = if (cerrando) 0.36f else 0.5f; m.amortiguacion = if (cerrando) 0.82f else 0.68f }
        avisarZona()
        removeCallbacks(reajuste); postDelayed(reajuste, 1500)
    }
    private val reajuste = Runnable { if (pendiente == null) avisarZona() }

    private fun medidas(v: Vista): Triple<Float, Float, Float> {
        // tarjetas: mismo margen a los dos lados que la barra de arriba (12 dp)
        val ancho = min(dp(372f), (if (anchoPantalla > 0f) anchoPantalla else resources.displayMetrics.widthPixels.toFloat()) - dp(24f))
        val c = dp(H); val rc = c / 2
        return when (v.clave) {
            "pastilla" -> Triple(dp(110f), c, rc)
            "isla" -> Triple(dp(96f), c, rc)
            "infoG" -> Triple(ancho, dp(112f), dp(32f))
            "musica" -> Triple(dp(176f), c, rc)
            "llamada" -> Triple(dp(186f), c, rc)
            "temporizador" -> Triple(dp(168f), c, rc)
            "nav" -> Triple(dp(176f), c, rc)
            "carga" -> Triple(dp(176f), c, rc)
            "sonido" -> Triple(dp(176f), c, rc)
            "mensaje" -> Triple(ancho, dp(116f), dp(32f))
            "mensajeB" -> Triple(ancho, dp(166f), dp(32f))
            "entrante" -> Triple(ancho, dp(86f), dp(32f))
            "llamadaG" -> Triple(ancho, dp(134f), dp(32f))
            "musicaG" -> Triple(ancho, dp(184f), dp(34f))
            "temporizadorG" -> Triple(ancho, dp(92f), dp(32f))
            "navG" -> Triple(ancho, dp(250f), dp(34f))
            else -> Triple(camR * 2, camR * 2, camR)
        }
    }

    // ------------------------------------------------------------------ zona táctil / ventana
    private val zona = RectF()
    private fun avisarZona() {
        // la ventana cubre lo que se ve ahora y lo que se va a ver, con margen para el rebote y la gota
        // El ancho de la ventana solo tiene dos tamaños (pequeña con sitio para la gota, o tarjeta): si la
        // ventana se moviera de lado en cada cambio, durante un fotograma la isla se ve desplazada (el «salto»).
        val hObj = max(mH.objetivo, mH.valor) * 1.08f + dp(8f)
        val grande = max(mW.objetivo, mW.valor) > dp(200f)
        if (grande) {
            val medio = min(dp(372f), (if (anchoPantalla > 0f) anchoPantalla else resources.displayMetrics.widthPixels.toFloat()) - dp(24f)) * 1.06f / 2 + dp(6f)
            zona.set(camX - medio, 0f, camX + medio, mTop.objetivo.coerceAtMost(mTop.valor) + hObj)
        } else {
            // pequeña: la ventana solo ocupa la isla (y la gota), para no tapar la barra de arriba
            // (si no, no se puede bajar la cortina desde los lados)
            val medio = max(mW.objetivo, mW.valor) * 1.06f / 2 + dp(4f)
            val izqGota = if (gota != null || mGs.valor > 1f) dp(H) + dp(12f) else 0f
            zona.set(camX - medio - izqGota, 0f, camX + medio, mTop.objetivo.coerceAtMost(mTop.valor) + max(mH.objetivo, mH.valor) + dp(4f))
        }
        val tocable = actual.clave != "reposo"
        if (zona != zonaEnviada || tocable != tocableEnviado) {
            zonaEnviada.set(zona); tocableEnviado = tocable
            alCambiarZona(zona, tocable)
        }
    }
    private val zonaEnviada = RectF()
    private var tocableEnviado = false

    // ------------------------------------------------------------------ bucle de animación
    private var ultimoFrame = 0L
    private var corriendo = false
    private fun invalidar() { if (!corriendo) { corriendo = true; ultimoFrame = 0L; Choreographer.getInstance().postFrameCallback(this) } }

    override fun doFrame(frameTimeNanos: Long) {
        val dt = if (ultimoFrame == 0L) 1f / 60f else ((frameTimeNanos - ultimoFrame) / 1e9f).coerceIn(0f, 0.05f)
        ultimoFrame = frameTimeNanos
        val ahora = SystemClock.uptimeMillis()
        // fase 2 del cambio: tras recogerse, abrir lo nuevo
        pendiente?.let { if (ahora - pendienteEn > 240) { pendiente = null; cambiar(it) } }
        var mueve = false
        for (m in listOf(mW, mH, mR, mTop)) mueve = m.paso(dt) or mueve
        // gota
        val g = gota
        mGs.ir(if (g != null) dp(H) else 0f)
        mGx.ir(if (g != null) -(mW.valor / 2 + dp(6f) + dp(H) / 2) else -(mW.valor / 2 - dp(H) / 2 + dp(4f)))
        mueve = mGx.paso(dt) or mueve
        mueve = mGs.paso(dt) or mueve
        Musica.paso(ahora / 1000f)
        val vivo = actual.cosa is Cosa.Musica && (actual.cosa as Cosa.Musica).sonando ||
            actual.cosa is Cosa.Llamada || actual.cosa is Cosa.Temporizador || g is Cosa.Temporizador || g is Cosa.Musica ||
            actual.clave == "infoG"
        val transicion = ahora - cambioEn < 500
        invalidate()
        if (!mueve && pendiente == null && !transicion) avisarZonaFinal()
        if (mueve || vivo || transicion || pendiente != null) {
            if (vivo && !mueve && !transicion) Choreographer.getInstance().postFrameCallbackDelayed(this, 16)  // ~30-60 fps
            else Choreographer.getInstance().postFrameCallback(this)
        } else corriendo = false
    }
    private var zonaFinalEn = ""
    private fun avisarZonaFinal() {
        val k = actual.clave + (gota?.clave ?: "")
        // cuando todo está quieto, la ventana se ajusta a lo que se ve (si no, al cerrar la tarjeta del
        // tiempo se quedaba grande y tapaba la barra de arriba)
        zonaFinalEn = k; avisarZona()
    }

    // ------------------------------------------------------------------ pintura
    private val negro = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.BLACK }
    private val filo = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = 0x1FFFFFFF; strokeWidth = dp(0.6f) }
    private val fuente = Typeface.create("sans-serif", Typeface.NORMAL)
    private fun peso(w: Int) = Typeface.create(fuente, w, false)
    private val tx = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
    private val lin = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND }
    private val rel = Paint(Paint.ANTI_ALIAS_FLAG)
    private val forma = Path()
    private val rect = RectF()
    private val toques = mutableListOf<Pair<RectF, () -> Unit>>()
    private var barraMusica: RectF? = null

    private val VERDE = 0xFF30D158.toInt(); private val ROJO = 0xFFFF453A.toInt(); private val NAR = 0xFFFF9F0A.toInt(); private val AZUL = 0xFF4C9BFF.toInt()
    private val GRIS = 0x8CFFFFFF.toInt(); private val GRIS2 = 0x21FFFFFF

    private var winX = 0f; private var winY = 0f
    var alMapa: ((RectF?, Float, Float) -> Unit)? = null
    private val zonaMapa = RectF()
    private val pos = IntArray(2)
    fun ponerOrigenVentana(x: Float, y: Float) { winX = x; winY = y; invalidate() }

    override fun onDraw(c: Canvas) {
        if (!iniciado) return
        // dónde está la ventana de verdad ahora mismo (no dónde le hemos pedido que se ponga)
        getLocationOnScreen(pos); winX = pos[0].toFloat(); winY = pos[1].toFloat()
        c.save(); c.translate(-winX, -winY)
        toques.clear(); barraMusica = null
        val w = max(mW.valor, 0.1f); val h = max(mH.valor, 0.1f); val r = mR.valor.coerceIn(0f, min(w, h) / 2)
        val x = camX - w / 2; val y = mTop.valor
        val reposoCasi = actual.clave == "reposo" && w < camR * 2 + dp(2f)
        // gota (primero, para que el puente quede debajo)
        val gs = mGs.valor
        if (gs > 1f && !reposoCasi) {
            val gx = camX + mGx.valor
            val gy = mTop.valor + dp(H) / 2
            c.drawCircle(gx, gy, gs / 2, negro)
            puente(c, gx, gy, gs / 2, x, y, h)
        }
        if (!reposoCasi) {
            rect.set(x, y, x + w, y + h)
            forma.reset(); forma.addRoundRect(rect, r, r, Path.Direction.CW)
            c.drawPath(forma, negro)
            if (h > dp(40f)) c.drawPath(forma, filo)
            // contenido
            c.save(); c.clipPath(forma)
            val ahora = SystemClock.uptimeMillis()
            val t = (ahora - cambioEn) / 1000f
            anterior?.let { a ->
                val ko = (t / 0.14f).coerceIn(0f, 1f)
                if (ko < 1f && a.cosa != null || ko < 1f && a.clave == "infoG") contenido(c, a, (1 - ko), 1f, false)
            }
            if (actual.cosa != null || actual.clave == "infoG") {
                val ki = Dibujo.salida(((t - 0.06f) / 0.3f))
                if (ki > 0f) contenido(c, actual, ki, Dibujo.mezcla(0.88f, 1f, ki), true)
            }
            c.restore()
        }
        // mapa 3D de la navegación (es una vista aparte, encima; aquí solo se le dice dónde va)
        alMapa?.let { f ->
            val t = (SystemClock.uptimeMillis() - cambioEn) / 1000f
            if (actual.clave == "navG" && !reposoCasi) {
                val (_, hh, _) = medidas(actual)
                val a = ((t - 0.28f) / 0.22f).coerceIn(0f, 1f) * ((h - dp(120f)) / (hh - dp(120f))).coerceIn(0f, 1f)
                zonaMapa.set(x + dp(12f) - winX, y + dp(100f) - winY, x + w - dp(12f) - winX, y + h - dp(12f) - winY)
                f(zonaMapa, a, dp(24f))
            } else f(null, 0f, 0f)
        }
        // contenido de la gota
        if (gs > dp(H) * 0.6f) gota?.let { contenidoGota(c, it, camX + mGx.valor, mTop.valor + dp(H) / 2, ((gs - dp(H) * 0.6f) / (dp(H) * 0.4f)).coerceIn(0f, 1f)) }
        c.restore()
    }

    /** Puente de tinta entre la gota y la isla mientras están cerca (como una gota de agua). */
    private val pp = Path()
    private fun puente(c: Canvas, gx: Float, gy: Float, gr: Float, x: Float, y: Float, h: Float) {
        val borde = x + min(h, dp(H)) / 2
        val dist = borde - gx
        val maxD = dp(H) * 1.15f
        if (dist <= 0f || dist > maxD + gr) return
        val k = 1f - ((dist - gr) / maxD).coerceIn(0f, 1f)
        if (k <= 0f) return
        val cuello = gr * (0.25f + 0.6f * k)
        val cy = y + dp(H) / 2
        pp.reset()
        pp.moveTo(gx, gy - gr * 0.95f)
        pp.cubicTo(gx + (borde - gx) * 0.5f, cy - cuello, gx + (borde - gx) * 0.5f, cy - cuello, borde, cy - dp(H) / 2 + 0.5f)
        pp.lineTo(borde, cy + dp(H) / 2 - 0.5f)
        pp.cubicTo(gx + (borde - gx) * 0.5f, cy + cuello, gx + (borde - gx) * 0.5f, cy + cuello, gx, gy + gr * 0.95f)
        pp.close()
        c.drawPath(pp, negro)
    }

    // ---------------------------------------------------------------- contenidos
    private fun contenido(c: Canvas, v: Vista, alfa: Float, escala: Float, vivo: Boolean) {
        val (w, h, _) = medidas(v)
        val x = camX - w / 2; val y = camY - dp(H) / 2
        c.save()
        c.scale(escala, escala, camX, y)
        val capa = c.saveLayerAlpha(x - dp(40f), y - dp(10f), x + w + dp(40f), y + h + dp(10f), (alfa * 255).toInt())
        if (alfa < 0.98f && !vivo) desenfoque(6f * (1 - alfa)) else if (alfa < 0.98f) desenfoque(7f * (1 - alfa)) else desenfoque(0f)
        when (val k = v.cosa) {
            is Cosa.Musica -> if (v.grande) musicaGrande(c, k, x, y, w, vivo) else musica(c, k, x, y, w)
            is Cosa.Llamada -> if (v.clave == "entrante") entrante(c, k, x, y, w, vivo) else if (v.grande) llamadaGrande(c, k, x, y, w, vivo) else llamada(c, k, x, y, w)
            is Cosa.Temporizador -> if (v.grande) temporizadorGrande(c, k, x, y, w, vivo) else temporizador(c, k, x, y, w)
            is Cosa.Navegacion -> if (v.grande) navGrande(c, k, x, y, w) else nav(c, k, x, y, w)
            is Cosa.Mensaje -> mensaje(c, k, x, y, w, v.clave == "mensajeB", vivo)
            is Cosa.Carga -> carga(c, k, x, y, w)
            is Cosa.Sonido -> sonido(c, k, x, y, w)
            null -> if (v.clave == "infoG") info(c, x, y, w, vivo)
        }
        desenfoque(0f)
        c.restoreToCount(capa)
        c.restore()
    }

    private var blur = 0f
    private fun desenfoque(px: Float) {
        if (abs(px - blur) < 0.3f) return
        blur = px
        val f = if (px > 0.5f) BlurMaskFilter(dp(px), BlurMaskFilter.Blur.NORMAL) else null
        tx.maskFilter = f; lin.maskFilter = f; rel.maskFilter = f
    }

    private fun texto(c: Canvas, s: String, x: Float, base: Float, tam: Float, peso: Int, color: Int, maxAncho: Float = 9999f, derecha: Boolean = false) {
        tx.textSize = dp(tam); tx.typeface = peso(peso); tx.color = color
        tx.fontFeatureSettings = "tnum"
        val t = TextUtils.ellipsize(s, tx, maxAncho, TextUtils.TruncateAt.END).toString()
        val xx = if (derecha) x - tx.measureText(t) else x
        c.drawText(t, xx, base, tx)
    }
    private fun ancho(s: String, tam: Float, peso: Int): Float { tx.textSize = dp(tam); tx.typeface = peso(peso); return tx.measureText(s) }

    private fun icono(c: Canvas, n: String, x: Float, y: Float, s: Float, color: Int, grosor: Float = 1.8f) {
        lin.color = color; lin.strokeWidth = grosor * s / 24f * 1.0f * (24f / 16f).coerceAtMost(1.6f)
        lin.strokeWidth = dp(grosor) * (s / dp(16f)).coerceIn(0.8f, 1.5f)
        Dibujo.linea(c, n, x, y, s, lin)
    }

    private fun ondas(c: Canvas, n: Int, cols: IntArray, xDer: Float, cy: Float, alto: Float, anchoBarra: Float) {
        val gap = dp(2.2f)
        var x = xDer - n * anchoBarra - (n - 1) * gap
        for (i in 0 until n) {
            val nivel = Musica.niveles[(i * Musica.niveles.size / n).coerceAtMost(Musica.niveles.size - 1)]
            val hh = max(dp(3f), alto * nivel)
            val col = cols[min(cols.size - 1, i * cols.size / n)]
            rel.color = col; rel.setShadowLayer(dp(5f), 0f, 0f, Dibujo.conAlfa(col, 0.55f))
            rect.set(x, cy - hh / 2, x + anchoBarra, cy + hh / 2)
            c.drawRoundRect(rect, anchoBarra / 2, anchoBarra / 2, rel)
            x += anchoBarra + gap
        }
        rel.clearShadowLayer()
    }

    private var portadaBmp: Bitmap? = null
    private var portadaShader: BitmapShader? = null
    private val pPortada = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val mat = android.graphics.Matrix()
    private fun portada(c: Canvas, m: Cosa.Musica, x: Float, y: Float, s: Float, radio: Float) {
        val b = m.portada
        rect.set(x, y, x + s, y + s)
        if (b == null) {
            rel.shader = LinearGradient(x, y, x + s, y + s, m.colores[0], m.colores[2], Shader.TileMode.CLAMP)
            c.drawRoundRect(rect, radio, radio, rel); rel.shader = null; return
        }
        if (b !== portadaBmp) { portadaBmp = b; portadaShader = BitmapShader(b, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP) }
        val esc = s / min(b.width, b.height)
        mat.setScale(esc, esc); mat.postTranslate(x - (b.width * esc - s) / 2, y - (b.height * esc - s) / 2)
        portadaShader!!.setLocalMatrix(mat)
        pPortada.shader = portadaShader
        c.drawRoundRect(rect, radio, radio, pPortada)
    }

    private fun mmss(ms: Long): String { val s = ms / 1000; return if (s >= 3600) "%d:%02d:%02d".format(s / 3600, s / 60 % 60, s % 60) else "%d:%02d".format(s / 60, s % 60) }

    // pequeñas ------------------------------------------------------------
    private fun musica(c: Canvas, m: Cosa.Musica, x: Float, y: Float, w: Float) {
        portada(c, m, x + dp(5f), y + dp(4.5f), dp(21f), dp(6f))
        ondas(c, 6, m.colores, x + w - dp(11f), y + dp(H) / 2, dp(14f), dp(2.6f))
        toques += RectF(x, y, x + w, y + dp(H)) to { abrir() }
    }
    private fun llamada(c: Canvas, l: Cosa.Llamada, x: Float, y: Float, w: Float) {
        icono(c, "tel", x + dp(12f), y + dp(7.5f), dp(15f), VERDE, 2f)
        texto(c, mmss(System.currentTimeMillis() - l.desde), x + dp(33f), y + dp(19.5f), 12.5f, 600, VERDE)
        ondas(c, 5, intArrayOf(VERDE), x + w - dp(11f), y + dp(H) / 2, dp(13f), dp(2.6f))
        toques += RectF(x, y, x + w, y + dp(H)) to { abrir() }
    }
    private fun temporizador(c: Canvas, t: Cosa.Temporizador, x: Float, y: Float, w: Float) {
        icono(c, "crono", x + dp(10f), y + dp(7f), dp(16f), NAR, 2f)
        texto(c, if (t.sinTiempo) "En marcha" else mmss(t.restante() + 999), x + w - dp(11f), y + dp(20f), 13.5f, 600, NAR, derecha = true)
        toques += RectF(x, y, x + w, y + dp(H)) to { abrir() }
    }
    private fun nav(c: Canvas, n: Cosa.Navegacion, x: Float, y: Float, w: Float) {
        icono(c, "flecha", x + dp(11f), y + dp(7f), dp(16f), AZUL, 2.2f)
        texto(c, n.distancia, x + w - dp(11f), y + dp(19.5f), 13f, 600, AZUL, maxAncho = w / 2 - dp(20f), derecha = true)
        toques += RectF(x, y, x + w, y + dp(H)) to { abrir() }
    }
    private fun carga(c: Canvas, k: Cosa.Carga, x: Float, y: Float, w: Float) {
        icono(c, "rayo", x + dp(12f), y + dp(7f), dp(16f), VERDE, 2f)
        // batería
        val bx = x + w - dp(9f) - dp(24f); val by = y + dp(9f)
        lin.color = Dibujo.conAlfa(VERDE, 0.5f); lin.strokeWidth = dp(1.2f)
        rect.set(bx, by, bx + dp(19.5f), by + dp(10.5f)); c.drawRoundRect(rect, dp(3.2f), dp(3.2f), lin)
        rel.color = VERDE; rect.set(bx + dp(1.7f), by + dp(1.7f), bx + dp(1.7f) + dp(16.2f) * k.porcentaje / 100f, by + dp(8.8f)); c.drawRoundRect(rect, dp(1.7f), dp(1.7f), rel)
        texto(c, "${k.porcentaje} %", bx - dp(6f), y + dp(19.5f), 12.5f, 600, VERDE, derecha = true)
    }
    private fun sonido(c: Canvas, s: Cosa.Sonido, x: Float, y: Float, w: Float) {
        val (ic, txt, col) = when (s.modo) {
            AudioManager.RINGER_MODE_SILENT -> Triple("campanaNo", "Silencio", NAR)
            AudioManager.RINGER_MODE_VIBRATE -> Triple("vibrar", "Vibración", NAR)
            else -> Triple("campana", "Sonido", Color.WHITE)
        }
        icono(c, ic, x + dp(12f), y + dp(7.5f), dp(15f), col, 2f)
        texto(c, txt, x + dp(34f), y + dp(19.5f), 12.5f, 600, Color.WHITE)
        rel.color = col; c.drawCircle(x + w - dp(16f), y + dp(H) / 2, dp(4f), rel)
    }

    // grandes -------------------------------------------------------------
    private fun cabecera(c: Canvas, izq: String, der: String, x: Float, y: Float, w: Float, icono: Bitmap? = null) {
        var tx0 = x + dp(20f)
        if (icono != null) { rect.set(tx0, y + dp(11.5f), tx0 + dp(15f), y + dp(26.5f)); c.drawBitmap(icono, null, rect, pPortada.apply { shader = null }); tx0 += dp(21f) }
        texto(c, izq, tx0, y + dp(23f), 11.5f, 550, GRIS, maxAncho = w / 2 - dp(40f))
        texto(c, der, x + w - dp(20f), y + dp(23f), 11.5f, 550, GRIS, derecha = true, maxAncho = w / 2 - dp(30f))
    }
    private fun avatar(c: Canvas, nombre: String, cx: Float, cy: Float, s: Float) {
        rel.shader = LinearGradient(0f, cy - s / 2, 0f, cy + s / 2, 0xFFA3A8B5.toInt(), 0xFF7C818F.toInt(), Shader.TileMode.CLAMP)
        c.drawCircle(cx, cy, s / 2, rel); rel.shader = null
        val ini = Dibujo.iniciales(nombre)
        tx.textSize = s * 0.4f; tx.typeface = peso(600); tx.color = Color.WHITE
        c.drawText(ini, cx - tx.measureText(ini) / 2, cy + tx.textSize * 0.36f, tx)
    }
    private fun boton(c: Canvas, txt: String, x: Float, y: Float, w: Float, h: Float, fondo: Int, color: Int, accion: () -> Unit) {
        rel.color = fondo; rect.set(x, y, x + w, y + h); c.drawRoundRect(rect, h / 2, h / 2, rel)
        texto(c, txt, x + (w - ancho(txt, 13.5f, 600)) / 2, y + h / 2 + dp(4.8f), 13.5f, 600, color)
        toques += RectF(x, y, x + w, y + h) to accion
    }
    private fun redondo(c: Canvas, ic: String, cx: Float, cy: Float, s: Float, fondo: Int, color: Int, accion: () -> Unit) {
        rel.color = fondo; c.drawCircle(cx, cy, s / 2, rel)
        icono(c, ic, cx - s * 0.24f, cy - s * 0.24f, s * 0.48f, color, 2.2f)
        toques += RectF(cx - s / 2, cy - s / 2, cx + s / 2, cy + s / 2) to accion
    }

    private fun mensaje(c: Canvas, m: Cosa.Mensaje, x: Float, y: Float, w: Float, botones: Boolean, vivo: Boolean) {
        cabecera(c, m.app, "ahora", x, y, w, m.icono)
        avatar(c, m.quien, x + dp(39f), y + dp(63f), dp(42f))
        val tx0 = x + dp(72f); val anchoT = w - dp(92f)
        texto(c, m.quien, tx0, y + dp(57f), 15f, 600, Color.WHITE, anchoT)
        tx.textSize = dp(14f); tx.typeface = peso(400); tx.color = 0xB8FFFFFF.toInt()
        val sl = StaticLayout.Builder.obtain(m.texto, 0, m.texto.length, tx, anchoT.toInt()).setMaxLines(2)
            .setEllipsize(TextUtils.TruncateAt.END).setAlignment(Layout.Alignment.ALIGN_NORMAL).setLineSpacing(0f, 1.05f).build()
        c.save(); c.translate(tx0, y + dp(62f)); sl.draw(c); c.restore()
        if (vivo) toques += RectF(x, y, x + w, y + dp(116f)) to { lanzar(m.abrir); Centro.cerrarMomento() }
        if (botones) {
            val bw = (w - dp(40f)) / 2
            boton(c, "Responder", x + dp(16f), y + dp(116f), bw, dp(34f), GRIS2, Color.WHITE) { lanzar(m.abrir); Centro.cerrarMomento() }
            boton(c, if (m.leido != null) "Marcar leído" else "Cerrar", x + dp(24f) + bw, y + dp(116f), bw, dp(34f), GRIS2, Color.WHITE) { lanzar(m.leido); Centro.cerrarMomento() }
        }
    }

    private fun entrante(c: Canvas, l: Cosa.Llamada, x: Float, y: Float, w: Float, vivo: Boolean) {
        avatar(c, l.nombre, x + dp(37f), y + dp(43f), dp(46f))
        texto(c, l.nombre, x + dp(72f), y + dp(41f), 16f, 600, Color.WHITE, maxAncho = w - dp(200f))
        texto(c, "móvil", x + dp(72f), y + dp(59f), 12.5f, 500, GRIS)
        redondo(c, "colgar", x + w - dp(14f) - dp(46f) - dp(10f) - dp(23f), y + dp(43f), dp(46f), ROJO, Color.WHITE) { Telefono.colgar(context, l.colgar); abierta = false; Centro.refrescar() }
        redondo(c, "tel", x + w - dp(14f) - dp(23f), y + dp(43f), dp(46f), VERDE, Color.WHITE) { Telefono.coger(context, l.coger); Centro.refrescar() }
        if (vivo) toques.add(0, RectF(x, y, x + w - dp(130f), y + dp(86f)) to { lanzar(l.abrir) })
    }

    private fun llamadaGrande(c: Canvas, l: Cosa.Llamada, x: Float, y: Float, w: Float, vivo: Boolean) {
        icono(c, "tel", x + dp(20f), y + dp(12.5f), dp(13f), VERDE, 2f)
        texto(c, mmss(System.currentTimeMillis() - l.desde), x + dp(39f), y + dp(23f), 11.5f, 600, VERDE)
        ondas(c, 5, intArrayOf(VERDE), x + w - dp(20f), y + dp(19f), dp(12f), dp(2.4f))
        avatar(c, l.nombre, x + dp(37f), y + dp(63f), dp(38f))
        texto(c, l.nombre, x + dp(66f), y + dp(60f), 15f, 600, Color.WHITE, maxAncho = w - dp(90f))
        texto(c, "móvil", x + dp(66f), y + dp(77f), 12.5f, 500, GRIS)
        // botones dentro de la tarjeta, con el mismo margen abajo que a los lados
        val by = y + dp(90f); val bh = dp(30f)
        boton(c, "Abrir", x + dp(20f), by, dp(96f), bh, GRIS2, Color.WHITE) { lanzar(l.abrir) }
        rel.color = ROJO; val bx = x + w - dp(20f) - dp(68f); rect.set(bx, by, bx + dp(68f), by + bh)
        c.drawRoundRect(rect, bh / 2, bh / 2, rel)
        icono(c, "colgar", bx + dp(25f), by + dp(6f), dp(18f), Color.WHITE, 2f)
        toques += RectF(rect) to { Telefono.colgar(context, l.colgar); abierta = false; Centro.refrescar() }
    }

    private fun musicaGrande(c: Canvas, m: Cosa.Musica, x: Float, y: Float, w: Float, vivo: Boolean) {
        val h = dp(184f)
        // fondo teñido con el color de la portada
        rel.shader = LinearGradient(0f, y, 0f, y + h, intArrayOf(Dibujo.conAlfa(m.colores[1], 0.48f), Dibujo.conAlfa(m.colores[2], 0.2f), Dibujo.conAlfa(m.colores[2], 0.05f)), floatArrayOf(0f, .55f, 1f), Shader.TileMode.CLAMP)
        rect.set(x, y, x + w, y + h); c.drawRect(rect, rel); rel.shader = null
        // onda de cristal: cada golpe lanza un anillo de luz desde el botón de pausa
        if (vivo && Preferencias.ondaCristal && m.sonando) ondaCristal(c, m.colores[0], camX, y + dp(152f), x, y, w, h)
        cabecera(c, m.app.ifBlank { "Música" }, m.salida ?: "Este teléfono", x, y, w)
        portada(c, m, x + dp(18f), y + dp(44f), dp(50f), dp(10f))
        texto(c, m.titulo, x + dp(80f), y + dp(64f), 15f, 600, Color.WHITE, maxAncho = w - dp(170f))
        texto(c, m.artista, x + dp(80f), y + dp(83f), 13.5f, 500, GRIS, maxAncho = w - dp(170f))
        ondas(c, 9, m.colores, x + w - dp(20f), y + dp(69f), dp(22f), dp(3f))
        // progreso
        val pos = m.posicionAhora(); val dur = max(1L, m.duracionMs)
        val bx0 = x + dp(56f); val bx1 = x + w - dp(56f); val by = y + dp(113f)
        texto(c, mmss(pos), x + dp(20f), by + dp(4f), 11f, 500, GRIS)
        texto(c, "-" + mmss(max(0, m.duracionMs - pos)), x + w - dp(20f), by + dp(4f), 11f, 500, GRIS, derecha = true)
        rel.color = 0x2EFFFFFF; rect.set(bx0, by - dp(2.5f), bx1, by + dp(2.5f)); c.drawRoundRect(rect, dp(2.5f), dp(2.5f), rel)
        val fin = bx0 + (bx1 - bx0) * (pos.toFloat() / dur).coerceIn(0f, 1f)
        rel.shader = LinearGradient(bx0, 0f, bx1, 0f, m.colores[0], m.colores[1], Shader.TileMode.CLAMP)
        rect.set(bx0, by - dp(2.5f), fin, by + dp(2.5f)); c.drawRoundRect(rect, dp(2.5f), dp(2.5f), rel); rel.shader = null
        barraMusica = RectF(bx0, by - dp(14f), bx1, by + dp(14f))
        // controles
        val cy = y + dp(152f)
        controlRelleno(c, "ant", camX - dp(70f), cy, dp(26f)) { Musica.controlador?.transportControls?.skipToPrevious() }
        controlRelleno(c, if (m.sonando) "pausa" else "play", camX, cy, dp(32f)) {
            val tc = Musica.controlador?.transportControls; if (m.sonando) tc?.pause() else tc?.play()
        }
        controlRelleno(c, "sig", camX + dp(70f), cy, dp(26f)) { Musica.controlador?.transportControls?.skipToNext() }
        if (vivo) toques += RectF(x, y, x + w, y + dp(100f)) to { abrirApp(m) }
    }

    private val pRelleno = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
    private val pt = Path()
    private fun controlRelleno(c: Canvas, tipo: String, cx: Float, cy: Float, s: Float, accion: () -> Unit) {
        val u = s / 24f; val x0 = cx - s / 2; val y0 = cy - s / 2
        pRelleno.maskFilter = tx.maskFilter
        pt.reset()
        when (tipo) {
            "play" -> { pt.moveTo(x0 + 8 * u, y0 + 5.5f * u); pt.lineTo(x0 + 8 * u, y0 + 18.5f * u); pt.lineTo(x0 + 18.5f * u, y0 + 12 * u); pt.close() }
            "pausa" -> { rect.set(x0 + 6.5f * u, y0 + 5 * u, x0 + 10.5f * u, y0 + 19 * u); pt.addRoundRect(rect, 1.3f * u, 1.3f * u, Path.Direction.CW)
                rect.set(x0 + 13.5f * u, y0 + 5 * u, x0 + 17.5f * u, y0 + 19 * u); pt.addRoundRect(rect, 1.3f * u, 1.3f * u, Path.Direction.CW) }
            "ant" -> { pt.moveTo(x0 + 12 * u, y0 + 12 * u); pt.lineTo(x0 + 20 * u, y0 + 6 * u); pt.lineTo(x0 + 20 * u, y0 + 18 * u); pt.close()
                pt.moveTo(x0 + 4 * u, y0 + 12 * u); pt.lineTo(x0 + 12 * u, y0 + 6 * u); pt.lineTo(x0 + 12 * u, y0 + 18 * u); pt.close() }
            "sig" -> { pt.moveTo(x0 + 12 * u, y0 + 12 * u); pt.lineTo(x0 + 4 * u, y0 + 6 * u); pt.lineTo(x0 + 4 * u, y0 + 18 * u); pt.close()
                pt.moveTo(x0 + 20 * u, y0 + 12 * u); pt.lineTo(x0 + 12 * u, y0 + 6 * u); pt.lineTo(x0 + 12 * u, y0 + 18 * u); pt.close() }
        }
        c.drawPath(pt, pRelleno)
        toques += RectF(cx - dp(24f), cy - dp(22f), cx + dp(24f), cy + dp(22f)) to accion
    }

    private val pOnda = Paint(Paint.ANTI_ALIAS_FLAG)
    private fun ondaCristal(c: Canvas, tinte: Int, ox: Float, oy: Float, x: Float, y: Float, w: Float, h: Float) {
        val alc = hypot(max(ox - x, x + w - ox), max(oy - y, y + h - oy)) + dp(12f)
        val ahora = SystemClock.uptimeMillis()
        for (g in Musica.golpesRecientes(ahora)) {
            val a = (ahora - g.t).toFloat()
            val dur = if (g.fuerte) 1150f else 620f
            if (a < 0 || a > dur) continue
            val p = 1f - (1f - a / dur).pow(3)
            val r = alc * (0.04f + p * if (g.fuerte) 1f else 0.55f)
            val op = g.fuerza * (1 - p).pow(1.4f) * min(1f, p * 12f)
            if (r < 2f || op <= 0.01f) continue
            pOnda.shader = RadialGradient(ox, oy, r,
                intArrayOf(0, 0, 0x12FFFFFF, 0x6BFFFFFF, 0x4D000000, Dibujo.conAlfa(tinte, 0.45f), 0),
                floatArrayOf(0f, 0.72f, 0.84f, 0.925f, 0.95f, 0.975f, 1f), Shader.TileMode.CLAMP)
            pOnda.alpha = (op * 255).toInt()
            c.drawCircle(ox, oy, r, pOnda)
        }
        pOnda.shader = null
    }

    private fun temporizadorGrande(c: Canvas, t: Cosa.Temporizador, x: Float, y: Float, w: Float, vivo: Boolean) {
        rel.color = Dibujo.conAlfa(NAR, 0.24f); c.drawCircle(x + dp(38f), y + dp(46f), dp(22f), rel)
        pRelleno.color = NAR; controlRelleno(c, if (t.enPausa) "play" else "pausa", x + dp(38f), y + dp(46f), dp(20f)) {
            if (t.pausar != null) lanzar(t.pausar)
            else { IslaServicio.instancia?.pulsarEnReloj(if (t.cronometro) listOf("Parar", "Reanudar", "Pausar", "Iniciar") else listOf("Pausar", "Reanudar", "Continuar"), t.abrir); abierta = false; Centro.refrescar() }
        }
        pRelleno.color = Color.WHITE
        redondo(c, "x", x + dp(92f), y + dp(46f), dp(44f), GRIS2, Color.WHITE) {
            if (t.cancelar != null) lanzar(t.cancelar)
            else { IslaServicio.instancia?.pulsarEnReloj(if (t.cronometro) listOf("Restablecer", "Reiniciar") else listOf("Cancelar", "Descartar"), t.abrir); abierta = false; Centro.refrescar() }
        }
        texto(c, t.etiqueta, x + w - dp(22f), y + dp(34f), 12f, 500, Dibujo.conAlfa(NAR, 0.85f), derecha = true, maxAncho = w / 2)
        if (t.sinTiempo) texto(c, "En marcha", x + w - dp(22f), y + dp(68f), 24f, 400, NAR, derecha = true)
        else texto(c, mmss(t.restante() + 999), x + w - dp(22f), y + dp(72f), 36f, 300, NAR, derecha = true)
        if (vivo) toques += RectF(x + dp(120f), y, x + w, y + dp(92f)) to { lanzar(t.abrir) }
    }

    private fun navGrande(c: Canvas, n: Cosa.Navegacion, x: Float, y: Float, w: Float) {
        rel.shader = LinearGradient(0f, y, 0f, y + dp(250f), 0xFF0B1330.toInt(), 0xFF121D45.toInt(), Shader.TileMode.CLAMP)
        rect.set(x, y, x + w, y + dp(250f)); c.drawRect(rect, rel); rel.shader = null
        // hueco del mapa (el mapa 3D se pone encima; si no carga, se ve este fondo con la flecha)
        rel.color = 0xFF0E1838.toInt(); rect.set(x + dp(12f), y + dp(100f), x + w - dp(12f), y + dp(238f)); c.drawRoundRect(rect, dp(24f), dp(24f), rel)
        rel.color = 0x24FFFFFF; rect.set(x + dp(16f), y + dp(34f), x + dp(16f) + dp(44f), y + dp(78f)); c.drawRoundRect(rect, dp(12f), dp(12f), rel)
        val fl = n.flecha
        if (fl != null) { rect.inset(dp(8f), dp(8f)); c.drawBitmap(fl, null, rect, pPortada.apply { shader = null }) }
        else icono(c, "flecha", x + dp(26f), y + dp(44f), dp(24f), Color.WHITE, 2.4f)
        texto(c, n.distancia, x + dp(72f), y + dp(58f), 21f, 650, Color.WHITE, maxAncho = w - dp(100f))
        texto(c, n.calle, x + dp(72f), y + dp(78f), 12.5f, 500, 0x99FFFFFF.toInt(), maxAncho = w - dp(100f))
        n.llegada?.let { texto(c, it, x + w - dp(20f), y + dp(23f), 11.5f, 550, GRIS, derecha = true, maxAncho = w / 2 - dp(30f)) }
        toques += RectF(x, y, x + w, y + dp(250f)) to { lanzar(n.abrir) }
    }

    // ---------------------------------------------------------------- isla sin nada: hora, fecha, tiempo y batería
    private val fFecha = java.text.SimpleDateFormat("EEEE, d 'de' MMMM", java.util.Locale("es", "ES"))
    private fun info(c: Canvas, x: Float, y: Float, w: Float, vivo: Boolean) {
        val ahora = java.util.Date()
        val bm = context.getSystemService(android.os.BatteryManager::class.java)
        val pct = bm?.getIntProperty(android.os.BatteryManager.BATTERY_PROPERTY_CAPACITY) ?: 0
        val cargando = bm?.isCharging == true
        // cabecera: fecha y batería
        texto(c, fFecha.format(ahora).replaceFirstChar { it.uppercase() }, x + dp(20f), y + dp(23f), 11.5f, 550, GRIS, maxAncho = w - dp(110f))
        val colB = if (cargando) VERDE else if (pct <= 15) ROJO else Color.WHITE
        val bx = x + w - dp(20f) - dp(22f); val byy = y + dp(13.5f)
        lin.color = Dibujo.conAlfa(colB, 0.5f); lin.strokeWidth = dp(1.1f)
        rect.set(bx, byy, bx + dp(19f), byy + dp(10f)); c.drawRoundRect(rect, dp(3f), dp(3f), lin)
        rel.color = colB; rect.set(bx + dp(1.6f), byy + dp(1.6f), bx + dp(1.6f) + dp(15.8f) * pct / 100f, byy + dp(8.4f)); c.drawRoundRect(rect, dp(1.6f), dp(1.6f), rel)
        rect.set(bx + dp(19.8f), byy + dp(3.2f), bx + dp(21.2f), byy + dp(6.8f)); c.drawRoundRect(rect, dp(0.7f), dp(0.7f), rel)
        texto(c, "$pct %", bx - dp(6f), y + dp(23f), 11.5f, 600, if (cargando) VERDE else GRIS, derecha = true)
        // hora grande
        val hora = android.text.format.DateFormat.getTimeFormat(context).format(ahora)
        texto(c, hora, x + dp(19f), y + dp(88f), 44f, 250, Color.WHITE)
        // tiempo
        val d = Tiempo.dato
        val der = x + w - dp(20f)
        if (d != null) {
            val tg = "${d.grados}°"
            val anchoG = ancho(tg, 34f, 300)
            texto(c, tg, der, y + dp(74f), 34f, 300, Color.WHITE, derecha = true)
            icono(c, d.icono, der - anchoG - dp(34f), y + dp(46f), dp(28f), Color.WHITE, 1.7f)
            texto(c, "${d.texto} · ${d.max}° / ${d.min}°", der, y + dp(94f), 12f, 500, GRIS, derecha = true, maxAncho = w / 2)
        } else {
            val msg = if (Tiempo.hayPermiso(context)) "Buscando el tiempo…" else "Toca para ver el tiempo"
            icono(c, "solNube", der - dp(28f), y + dp(46f), dp(28f), GRIS, 1.7f)
            texto(c, msg, der, y + dp(94f), 12f, 500, GRIS, derecha = true, maxAncho = w / 2)
            if (vivo && !Tiempo.hayPermiso(context)) toques += RectF(x + w / 2, y, x + w, y + dp(112f)) to {
                try { context.startActivity(android.content.Intent(context, Ajustes::class.java).addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)) } catch (_: Exception) {}
                cerrar()
            }
        }
    }

    // ---------------------------------------------------------------- gota
    private fun contenidoGota(c: Canvas, g: Cosa, cx: Float, cy: Float, a: Float) {
        val capa = c.saveLayerAlpha(cx - dp(H), cy - dp(H), cx + dp(H), cy + dp(H), (a * 255).toInt())
        when (g) {
            is Cosa.Temporizador -> {
                val r = dp(8.5f)
                lin.color = Dibujo.conAlfa(NAR, 0.28f); lin.strokeWidth = dp(2.6f); c.drawCircle(cx, cy, r, lin)
                lin.color = NAR; rect.set(cx - r, cy - r, cx + r, cy + r)
                val barrido = if (g.cronometro) 360f * (g.restante() % 60_000L) / 60_000f
                    else 360f * g.restante() / max(1L, g.restante() + 60_000L).toFloat()
                c.drawArc(rect, -90f, barrido, false, lin)
            }
            is Cosa.Musica -> { portada(c, g, cx - dp(10f), cy - dp(10f), dp(20f), dp(6f)) }
            is Cosa.Llamada -> icono(c, "tel", cx - dp(7.5f), cy - dp(7.5f), dp(15f), VERDE, 2f)
            is Cosa.Navegacion -> icono(c, "flecha", cx - dp(8f), cy - dp(8f), dp(16f), AZUL, 2.2f)
            else -> {}
        }
        c.restoreToCount(capa)
        toques += RectF(cx - dp(H) / 2, cy - dp(H) / 2, cx + dp(H) / 2, cy + dp(H) / 2) to { abierta = true; Centro.refrescar() }
    }

    // ---------------------------------------------------------------- acciones
    private fun lanzar(pi: PendingIntent?) {
        if (pi == null) return
        try {
            val op = android.app.ActivityOptions.makeBasic()
            if (android.os.Build.VERSION.SDK_INT >= 34)
                op.setPendingIntentBackgroundActivityStartMode(android.app.ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED)
            pi.send(context, 0, null, null, null, null, op.toBundle())
        } catch (_: Exception) { try { pi.send() } catch (_: Exception) {} }
        abierta = false; Centro.refrescar()
    }
    private val cerrarInfo = Runnable { if (actual.clave == "infoG") cerrar() }
    private fun abrir() { abierta = true; performHapticFeedback(HapticFeedbackConstants.CONTEXT_CLICK); Centro.refrescar() }
    private fun abrirApp(m: Cosa.Musica) {
        val pi = Musica.controlador?.sessionActivity
        if (pi != null) lanzar(pi) else { abierta = false; Centro.refrescar() }
    }
    fun cerrar() { if (abierta || botonesMensaje) { abierta = false; botonesMensaje = false; Centro.refrescar() } }

    // ---------------------------------------------------------------- toques
    private var bajoX = 0f; private var bajoY = 0f; private var bajoEn = 0L
    private var arrastrandoBarra = false
    private var cortinaBajada = false
    private val largo = Runnable {
        if (actual.clave == "mensaje") { botonesMensaje = true; performHapticFeedback(HapticFeedbackConstants.LONG_PRESS); Centro.alargarMomento(8000); recalcular() }
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        val x = e.x + winX; val y = e.y + winY
        when (e.actionMasked) {
            MotionEvent.ACTION_OUTSIDE -> { if (actual.clave == "mensajeB" || actual.clave == "mensaje") Centro.cerrarMomento(); cerrar(); return true }
            MotionEvent.ACTION_DOWN -> {
                bajoX = x; bajoY = y; bajoEn = SystemClock.uptimeMillis(); cortinaBajada = false
                arrastrandoBarra = barraMusica?.contains(x, y) == true
                postDelayed(largo, 450)
            }
            MotionEvent.ACTION_MOVE -> {
                if (arrastrandoBarra) { buscar(x, false); return true }
                // deslizar hacia abajo sobre la isla pequeña: baja la cortina en cuanto se nota (no al soltar)
                if (!actual.grande && !cortinaBajada && y - bajoY > dp(14f)) {
                    cortinaBajada = true; removeCallbacks(largo)
                    IslaServicio.instancia?.performGlobalAction(
                        if (e.pointerCount >= 2) android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_QUICK_SETTINGS
                        else android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_NOTIFICATIONS)
                    return true
                }
                if (hypot(x - bajoX, y - bajoY) > dp(10f)) removeCallbacks(largo)
            }
            MotionEvent.ACTION_UP -> {
                removeCallbacks(largo)
                if (arrastrandoBarra) { buscar(x, true); arrastrandoBarra = false; return true }
                val dy = y - bajoY
                if (cortinaBajada) return true
                if (dy < -dp(24f)) {   // deslizar hacia arriba: recoger
                    if (actual.cosa is Cosa.Mensaje) Centro.cerrarMomento() else cerrar(); return true
                }
                if (SystemClock.uptimeMillis() - bajoEn < 450 && hypot(x - bajoX, y - bajoY) < dp(10f)) {
                    toques.firstOrNull { it.first.contains(x, y) }?.second?.invoke()
                        ?: run {
                            if (actual.clave == "infoG") cerrar()
                            else if (!actual.grande && actual.clave != "reposo") abrir()
                        }
                }
            }
            MotionEvent.ACTION_CANCEL -> removeCallbacks(largo)
        }
        return true
    }
    private fun buscar(x: Float, fin: Boolean) {
        val b = barraMusica ?: return
        val m = actual.cosa as? Cosa.Musica ?: return
        val k = ((x - b.left) / b.width()).coerceIn(0f, 1f)
        if (fin) Musica.controlador?.transportControls?.seekTo((m.duracionMs * k).toLong())
    }

    override fun onDetachedFromWindow() { super.onDetachedFromWindow(); Choreographer.getInstance().removeFrameCallback(this); corriendo = false }
}
