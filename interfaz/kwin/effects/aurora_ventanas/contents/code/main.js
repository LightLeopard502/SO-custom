/*
    Ventanas de Aurora: todo lo que hace una ventana (abrirse, cerrarse, maximizarse, colocarse en su
    hueco, venir al frente con Alt+Tab, encogerse al llevarla a la isla) con el mismo movimiento.

    El movimiento es un muelle de respuesta 0,42 s y amortiguación 0,86. Los efectos de KWin en
    JavaScript solo admiten curvas fijas: OutCubic en 0,46 s es la que sigue ese muelle más de cerca.
    Si algo cambia a mitad (maximizar y volver enseguida), el movimiento nuevo sale desde donde se ve
    la ventana en ese momento, sin saltos.

    Partes tomadas de los efectos «scale» y «maximize» de KWin (Vlad Zahorodnii, Martin Gräßlin; GPL-2.0-or-later).
*/

"use strict";

const NADA = {                      // estas pantallas ya llevan su propia animación
    "ksmserver ksmserver": [],
    "ksmserver-logout-greeter ksmserver-logout-greeter": [],
    "ksplashqml ksplashqml": [],
    "spectacle org.kde.spectacle": ["region-editor"],
};
const GENERICAS = ["org", "com", "io", "net", "app", "kde", "gnome", "client", "desktop", "aurora"];

// zona de la isla (arriba, en el centro): la misma que usa el script «aurora_colocar»
const ISLA_ANCHO = 340, ISLA_ALTO = 130, ENCOGIDA = 0.42;

class VentanasAurora {
    constructor() {
        this.iconos = [];
        this.elevada = null;
        this.isla = null;           // la isla, si está en marcha (sin ella no hay nada que encoger)
        this.cambiando = null;      // ventana que tenía el foco al abrir Alt+Tab
        effect.configChanged.connect(this.leer.bind(this));
        effect.animationEnded.connect(this.soltarCristal.bind(this));
        effects.windowAdded.connect(this.abierta.bind(this));
        effects.windowClosed.connect(this.cerrada.bind(this));
        effects.windowDeleted.connect((w) => { if (w === this.usando) { this.usando = null; } if (w === this.isla) { this.isla = null; } if (w === this.elevada) { this.elevada = null; } });
        effects.windowDataChanged.connect(this.datos.bind(this));
        effects.tabBoxAdded.connect(() => { this.cambiando = effects.activeWindow; });
        effects.tabBoxClosed.connect(this.alFrente.bind(this));
        effects.screenLockingChanged.connect((bloqueada) => { if (!bloqueada) { this.desbloqueada(); } });
        for (const w of effects.stackingOrder) {
            this.vigilar(w);
        }
        this.leer();
        effects.windowActivated.connect(this.enUso.bind(this));
        effects.desktopChanged.connect(this.revisarTodas.bind(this));
        effects.showingDesktopChanged.connect(this.revisarTodas.bind(this));
        this.enUso(effects.activeWindow);
    }

    leer() {
        this.largo = animationTime(660);        // 0,46 s con la velocidad de Aurora (factor 0,7)
        this.corto = animationTime(190);        // 0,13 s
        this.fundido = animationTime(320);
        // cuánto se apagan las ventanas que no se están usando: en claro, un punto; en oscuro, algo más
        const noche = String(effect.readConfig("Noche", false)) === "true";
        this.apagada = noche ? { luz: 0.80, color: 0.86 } : { luz: 0.955, color: 0.80 };
        this.iconos = [];
        for (const trozo of String(effect.readConfig("Iconos", "") || "").split(";")) {
            const m = trozo.match(/^(.+):(-?\d+),(-?\d+)$/);
            if (m) {
                this.iconos.push({ app: m[1].toLowerCase(), x: Number(m[2]), y: Number(m[3]) });
            }
        }
    }

    // --- qué ventanas se animan (mismo criterio que el efecto «scale» de KWin)
    static sirve(w) {
        if (!String(w.windowClass).trim()) {
            return false;           // las del propio KWin (el hueco de cristal, «¿Qué pones al lado?») se animan solas
        }
        if (w.width < 8 || w.height < 8) {
            return false;           // las invisibles que abre el portapapeles (wl-copy) un instante
        }
        if (w.windowClass == "plasmashell plasmashell" || w.windowClass == "plasmashell org.kde.plasmashell") {
            return w.hasDecoration;
        }
        const etiquetas = NADA[w.windowClass];
        if (etiquetas && (etiquetas.length === 0 || etiquetas.includes(w.tag))) {
            return false;
        }
        if (w.hasDecoration) {
            return true;
        }
        if (!w.moveable && !w.fullScreen) {
            return false;           // superficies del escritorio (isla, Aplicaciones, avisos): se mueven solas
        }
        if (w.popupWindow || w.lockScreen || w.outline || !w.managed) {
            return false;
        }
        return w.normalWindow || w.dialog;
    }

    cristal(w) {
        w.setData(Effect.WindowForceBackgroundContrastRole, true);
        w.setData(Effect.WindowForceBlurRole, true);
    }
    soltarCristal(w) {
        w.setData(Effect.WindowForceBackgroundContrastRole, null);
        w.setData(Effect.WindowForceBlurRole, null);
    }

    // centro del icono de esta app en el dock (o null)
    icono(w) {
        const nombres = String(w.windowClass).toLowerCase().split(" ");
        const partes = (t) => t.split(/[.\-_]/).filter((p) => p.length > 2 && !GENERICAS.includes(p));
        for (const i of this.iconos) {
            if (nombres.includes(i.app)) {
                return i;
            }
        }
        for (const i of this.iconos) {
            const suyas = partes(i.app);
            if (nombres.some((n) => partes(n).some((p) => suyas.includes(p)))) {
                return i;
            }
        }
        return null;
    }

    // --- abrir: sale de su icono del dock
    abierta(w) {
        this.vigilar(w);
        if (w.outline) {
            this.elevar(true);
        }
        if (effects.hasActiveFullScreenEffect || !VentanasAurora.sirve(w) || !w.visible
                || effect.isGrabbed(w, Effect.WindowAddedGrabRole)) {
            return;
        }
        const g = w.geometry;
        const suyo = w.normalWindow && !w.transientFor() ? this.icono(w) : null;
        let escala = 0.94, dx = 0, dy = w.normalWindow ? 18 : 0;
        if (suyo) {
            escala = 0.72;
            dx = (suyo.x - (g.x + g.width / 2)) * 0.55;
            dy = Math.max(-250, Math.min(250, suyo.y - (g.y + g.height / 2)));
        }
        this.cristal(w);
        w.auroraAbrir = animate({
            window: w,
            curve: QEasingCurve.OutCubic,
            duration: this.largo,
            animations: [
                { type: Effect.Scale, from: escala },
                { type: Effect.Translation, from: { value1: dx, value2: dy }, to: { value1: 0, value2: 0 } },
                { type: Effect.Opacity, from: 0, duration: this.corto, curve: QEasingCurve.OutQuad }
            ]
        });
    }

    // --- desbloquear: el fondo, que en el bloqueo está ampliado, se asienta en su sitio; la barra baja,
    //     el dock sube y las ventanas llegan un poco después
    desbloqueada() {
        const largo = animationTime(1360), medio = animationTime(710), espera = animationTime(100);
        for (const w of effects.stackingOrder) {
            if (w.deleted || w.minimized || !w.visible || w.lockScreen) {
                continue;
            }
            const alto = w.screen ? w.screen.geometry.height : 1080;
            const g = w.geometry;
            let mov = null, dura = medio, tras = espera;
            if (w.desktopWindow) {
                mov = [{ type: Effect.Scale, from: 1.2, to: 1 },
                       { type: Effect.Translation, from: { value1: 0, value2: -alto * 0.038 }, to: { value1: 0, value2: 0 } }];
                dura = largo;
                tras = 0;
            } else if (w === this.isla || w.dock) {
                const arriba = w === this.isla || g.y + g.height / 2 < w.screen.geometry.y + alto / 2;
                mov = [{ type: Effect.Translation, from: { value1: 0, value2: arriba ? -44 : 110 }, to: { value1: 0, value2: 0 } }];
            } else if (VentanasAurora.sirve(w)) {
                mov = [{ type: Effect.Scale, from: 0.96, to: 1 },
                       { type: Effect.Translation, from: { value1: 0, value2: 36 }, to: { value1: 0, value2: 0 } },
                       { type: Effect.Opacity, from: 0, to: 1, duration: this.corto * 2 }];
                tras = espera * 1.6;
            }
            if (mov) {
                animate({ window: w, curve: QEasingCurve.OutCubic, duration: dura, delay: tras, animations: mov });
            }
        }
    }

    // --- cerrar: se encoge un poco y se va
    cerrada(w) {
        if (w.lockScreen) {
            animate({ window: w, curve: QEasingCurve.OutQuad, duration: this.fundido, animations: [{ type: Effect.Opacity, from: 1, to: 0 }] });
            return;
        }
        if (w.outline) {
            this.elevar(false);
        }
        if (effects.hasActiveFullScreenEffect || !VentanasAurora.sirve(w) || !w.visible || w.skipsCloseAnimation
                || effect.isGrabbed(w, Effect.WindowClosedGrabRole)) {
            return;
        }
        this.quitar(w, "auroraAbrir");
        this.cristal(w);
        w.auroraCerrar = animate({
            window: w,
            curve: QEasingCurve.OutQuad,
            duration: this.corto,
            animations: [{ type: Effect.Scale, to: 0.93 }, { type: Effect.Opacity, to: 0 }]
        });
    }

    datos(w, papel) {
        if (papel == Effect.WindowAddedGrabRole && w.auroraAbrir && effect.isGrabbed(w, papel)) {
            this.quitar(w, "auroraAbrir");
            this.soltarCristal(w);
        } else if (papel == Effect.WindowClosedGrabRole && w.auroraCerrar && effect.isGrabbed(w, papel)) {
            this.quitar(w, "auroraCerrar");
            this.soltarCristal(w);
        }
    }

    quitar(w, cual) {
        if (w[cual]) {
            cancel(w[cual]);
            delete w[cual];
        }
    }

    // --- la ventana en uso se ve con toda su luz; las demás, un poco apagadas
    enUso(w) {
        // el escritorio, la barra, la isla o un menú no cuentan: la última ventana sigue siendo la de uso
        if (!w || !VentanasAurora.sirve(w)) {
            return;
        }
        this.usando = w;
        this.revisarTodas();
    }

    revisarTodas() {
        for (const w of effects.stackingOrder) {
            this.revisarLuz(w);
        }
    }

    // Minimizada, en otro escritorio o apartada al mostrar el escritorio. KWin sigue dibujando una ventana
    // mientras tenga algún movimiento puesto, aunque ya no esté (se ve, pero no se puede pulsar): al
    // ocultarse hay que quitárselos todos, y no ponerle ninguno hasta que vuelva.
    static oculta(w) {
        return w.minimized || !w.onCurrentDesktop || w.hiddenByShowDesktop;
    }

    dejarQuieta(w) {
        for (const cual of ["auroraLuz", "auroraAbrir", "auroraFrente", "auroraViaje", "auroraFundido", "auroraChica"]) {
            this.quitar(w, cual);
        }
        delete w.auroraMov;
        delete w.auroraAntes;
        delete w.auroraEncogida;
        w.auroraApagada = false;
        this.soltarCristal(w);
    }

    seUsa(w) {
        for (let v = this.usando, n = 0; v && n < 6; v = v.transientFor(), n++) {
            if (v === w) {
                return true;        // también la ventana a la que pertenece el diálogo abierto
            }
        }
        return false;
    }

    revisarLuz(w) {
        if (w.deleted || !(w.normalWindow || w.dialog) || !VentanasAurora.sirve(w)) {
            return;
        }
        if (VentanasAurora.oculta(w)) {
            this.dejarQuieta(w);
            return;
        }
        // un vídeo flotante o a pantalla completa no se apaga aunque se escriba en otra ventana
        const apagar = !!this.usando && !this.seUsa(w) && !w.keepAbove && !w.fullScreen;
        if (apagar === !!w.auroraApagada) {
            return;
        }
        const antes = w.auroraLuz;
        delete w.auroraLuz;
        w.auroraApagada = apagar;
        const a = this.apagada;
        const orden = { window: w, curve: QEasingCurve.OutCubic, duration: this.largo, keepAlive: false };
        if (apagar) {
            orden.animations = [{ type: Effect.Brightness, from: 1, to: a.luz }, { type: Effect.Saturation, from: 1, to: a.color }];
            w.auroraLuz = set(orden);
        } else {
            orden.animations = [{ type: Effect.Brightness, from: a.luz, to: 1 }, { type: Effect.Saturation, from: a.color, to: 1 }];
            w.auroraLuz = animate(orden);
        }
        if (antes) {
            cancel(antes);
        }
    }

    // --- Alt+Tab: al soltar, la ventana elegida viene al frente
    alFrente() {
        const w = effects.activeWindow;
        if (!w || w === this.cambiando || w.minimized || !VentanasAurora.sirve(w)) {
            return;
        }
        this.quitar(w, "auroraFrente");
        w.auroraFrente = animate({
            window: w, curve: QEasingCurve.OutCubic, duration: this.largo,
            animations: [{ type: Effect.Scale, from: 0.965 }]
        });
    }

    // --- maximizar, restaurar, colocar en su hueco, pantalla completa
    vigilar(w) {
        if (w.auroraVigilada) {
            return;
        }
        w.auroraVigilada = true;
        w.minimizedChanged.connect(() => { this.revisarLuz(w); });
        w.windowDesktopsChanged.connect(() => { this.revisarLuz(w); });
        w.windowFullScreenChanged.connect(() => { this.revisarLuz(w); });
        w.windowKeepAboveChanged.connect(() => { this.revisarLuz(w); });
        // la isla: la misma prueba que en el script «aurora_colocar»
        if (!w.moveable && w.width === 860 && w.height === 420 && /^python/.test(w.windowClass)) {
            this.isla = w;
            return;
        }
        w.windowFrameGeometryAboutToChange.connect(this.vaACambiar.bind(this));
        w.windowFrameGeometryChanged.connect(this.haCambiado.bind(this));
        w.windowMaximizedStateChanged.connect((v) => { v.auroraPedido = Date.now(); });
        w.windowFullScreenChanged.connect((v) => { v.auroraPedido = Date.now(); });
        w.windowStartUserMovedResized.connect(this.coge.bind(this));
        w.windowStepUserMovedResized.connect(this.lleva.bind(this));
        w.windowFinishUserMovedResized.connect(this.suelta.bind(this));
    }

    static seMueveSola(w) {
        return w.visible && !w.minimized && !w.move && !w.resize && !effects.hasActiveFullScreenEffect
                && VentanasAurora.sirve(w) && !w.deleted;
    }

    // dónde se ve ahora la ventana (a mitad de un movimiento no es donde está)
    seVe(w) {
        if (w.auroraMov && Date.now() - w.auroraMov.t >= this.largo) {
            delete w.auroraMov;
        }
        const g = w.geometry, m = w.auroraMov;
        let r = { x: g.x, y: g.y, width: g.width, height: g.height };
        if (m) {
            const k = Math.pow(1 - (Date.now() - m.t) / this.largo, 3);      // lo que falta (OutCubic)
            r = { x: m.a.x + (m.de.x - m.a.x) * k, y: m.a.y + (m.de.y - m.a.y) * k,
                  width: m.a.width + (m.de.width - m.a.width) * k, height: m.a.height + (m.de.height - m.a.height) * k };
        }
        const e = this.escalaAhora(w);
        if (e < 1) {
            const c = w.auroraAgarre;
            r = { x: r.x + c.x * r.width * (1 - e), y: r.y + c.y * r.height * (1 - e), width: r.width * e, height: r.height * e };
        }
        return r;
    }

    vaACambiar(w) {
        if (!VentanasAurora.seMueveSola(w)) {
            return;
        }
        w.auroraAntes = this.seVe(w);
        // la imagen de antes se funde con la nueva: sin estirones
        if (!w.auroraFundido || !retarget(w.auroraFundido, 1.0, this.fundido)) {
            w.auroraFundido = animate({
                window: w, curve: QEasingCurve.OutQuad, duration: this.fundido,
                animations: [{ type: Effect.CrossFadePrevious, from: 0, to: 1 }]
            });
        }
    }

    haCambiado(w, vieja) {
        const antes = w.auroraAntes;
        delete w.auroraAntes;
        if (!antes) {
            return;
        }
        const g = w.geometry;
        const muda = Math.abs(g.width - vieja.width) + Math.abs(g.height - vieja.height);
        const salta = Math.abs(g.x - vieja.x) + Math.abs(g.y - vieja.y);
        const pedido = w.auroraPedido && Date.now() - w.auroraPedido < 1000;
        // Una app que solo cambia su propio tamaño (sin moverse de sitio) no se anima
        if (!w.auroraMov && !w.auroraEncogida && !pedido && (salta < 2 || salta + muda < 24)) {
            this.quitar(w, "auroraFundido");
            return;
        }
        this.quitar(w, "auroraViaje");
        this.quitar(w, "auroraChica");
        delete w.auroraEncogida;
        this.cristal(w);
        w.auroraMov = { t: Date.now(), de: antes, a: { x: g.x, y: g.y, width: g.width, height: g.height } };
        w.auroraViaje = animate({
            window: w, curve: QEasingCurve.OutCubic, duration: this.largo,
            animations: [
                { type: Effect.Size,
                  from: { value1: antes.width, value2: antes.height }, to: { value1: g.width, value2: g.height } },
                { type: Effect.Translation,
                  from: { value1: antes.x - g.x - (g.width - antes.width) / 2, value2: antes.y - g.y - (g.height - antes.height) / 2 },
                  to: { value1: 0, value2: 0 } }
            ]
        });
        if (w.auroraFundido) {
            retarget(w.auroraFundido, 1.0, this.fundido);
        }
    }

    // --- arrastrar: al acercarla a la isla se encoge en la mano
    escalaAhora(w) {
        const m = w.auroraEncogida;
        if (!m) {
            return 1;
        }
        const p = Math.min(1, (Date.now() - m.t) / Math.max(1, m.dura));
        return m.a + (m.de - m.a) * Math.pow(1 - p, 3);
    }

    coge(w) {
        if (!w.move) {
            return;
        }
        const g = w.geometry, c = effects.cursorPos;
        w.auroraAgarre = { x: (c.x - g.x) / Math.max(1, g.width), y: (c.y - g.y) / Math.max(1, g.height) };
        delete w.auroraMov;
        this.quitar(w, "auroraViaje");
        this.quitar(w, "auroraFundido");
    }

    // el hueco de cristal que enseña dónde va a caer se dibuja debajo de la ventana (y la isla, encima)
    elevar(si) {
        const w = si ? effects.stackingOrder.find((v) => v.move) : this.elevada;
        if (!w) {
            return;
        }
        this.elevada = si ? w : null;
        effects.setElevatedWindow(w, si);
        if (this.isla) {
            effects.setElevatedWindow(this.isla, si);
        }
    }

    escalar(w, a) {
        const de = this.escalaAhora(w);
        if (Math.abs(de - a) < 0.005 && w.auroraEncogida && w.auroraEncogida.a === a) {
            return;
        }
        const g = w.geometry, c = w.auroraAgarre;
        const lado = (e) => ({ value1: (c.x - 0.5) * g.width * (1 - e), value2: (c.y - 0.5) * g.height * (1 - e) });
        this.quitar(w, "auroraChica");
        w.auroraEncogida = { t: Date.now(), de: de, a: a, dura: this.largo };
        const orden = { window: w, curve: QEasingCurve.OutCubic, duration: this.largo,
                        animations: [{ type: Effect.Scale, from: de, to: a },
                                     { type: Effect.Translation, from: lado(de), to: lado(a) }] };
        w.auroraChica = a < 1 ? set(orden) : animate(orden);
        if (a === 1 && de > 0.995) {
            delete w.auroraEncogida;
        }
    }

    lleva(w) {
        if (!w.move || !w.auroraAgarre || !w.normalWindow || !this.isla || this.isla.screen !== w.screen) {
            return;
        }
        const c = effects.cursorPos;
        const p = w.screen.geometry;
        const cerca = c.y - p.y < ISLA_ALTO && Math.abs(c.x - (p.x + p.width / 2)) < ISLA_ANCHO;
        const encogida = w.auroraEncogida && w.auroraEncogida.a < 1;
        if (cerca && !encogida) {
            this.escalar(w, ENCOGIDA);
        } else if (!cerca && encogida) {
            this.escalar(w, 1);
        }
    }

    suelta(w) {
        this.elevar(false);
        if (w.auroraEncogida && w.auroraEncogida.a < 1) {
            this.escalar(w, 1);     // si cae en un hueco, «haCambiado» sigue desde aquí
        }
    }
}

new VentanasAurora();
