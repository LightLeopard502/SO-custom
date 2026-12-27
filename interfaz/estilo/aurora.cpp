// Estilo «aurora»: es Kvantum (tema Aurora) con un añadido para los AVISOS de confirmación
// (KMessageDialog de KDE y QMessageBox de Qt): en vez de la ventana normal con barra de título,
// icono y botones Sí/Cancelar, se dibujan como en las maquetas de Aurora:
//   tarjeta de cristal redondeada (con desenfoque detrás), sin barra de título ni icono,
//   título en negrita + texto gris debajo, y dos botones en pastilla del mismo ancho
//   (Cancelar a la izquierda y la acción a la derecha; la peligrosa en rojo suave).
// Todo lo demás lo pinta Kvantum tal cual (QProxyStyle).
// «aurora» usa Kvantum claro y «aurora-dark» Kvantum oscuro (igual que kvantum/kvantum-dark).

#include <QApplication>
#include <QBoxLayout>
#include <QCheckBox>
#include <QDialogButtonBox>
#include <QEvent>
#include <QFileInfo>
#include <QLabel>
#include <QLibrary>
#include <QLibraryInfo>
#include <QGridLayout>
#include <QLayout>
#include <QListWidget>
#include <QIcon>
#include <QMenu>
#include <QMouseEvent>
#include <QStyleOptionMenuItem>
#include <QPainter>
#include <QPainterPath>
#include <QPointer>
#include <QProxyStyle>
#include <QPushButton>
#include <QRegularExpression>
#include <QStyleFactory>
#include <QStyleOptionButton>
#include <QStylePlugin>
#include <QTextDocument>
#include <QWindow>
#include <QSurfaceFormat>
#include <QDebug>
#ifdef CON_DESENFOQUE
#include <KWindowEffects>
#endif

namespace {

const int SOMBRA = 28;   // margen transparente alrededor de la tarjeta (para la sombra)
const int RADIO = 24;    // esquinas de la tarjeta
const int ANCHO = 372;   // ancho del texto (la tarjeta mide esto + 2×24)

bool esAviso(const QWidget *w)
{
    return w && w->isWindow() && (w->inherits("KMessageDialog") || w->inherits("QMessageBox"));
}

bool oscuro(const QWidget *w)
{
    return w->palette().color(QPalette::Window).lightness() < 128;
}

QRectF tarjeta(const QWidget *w)
{
    return QRectF(w->rect()).adjusted(SOMBRA, SOMBRA - 6, -SOMBRA, -SOMBRA - 6);
}

QPainterPath forma(const QRectF &r, qreal radio)
{
    QPainterPath p;
    p.addRoundedRect(r, radio, radio);
    return p;
}

QString sinAtajo(QString t)
{
    t.replace(QLatin1String("&&"), QStringLiteral("\x01"));
    t.remove(QLatin1Char('&'));
    t.replace(QStringLiteral("\x01"), QStringLiteral("&"));
    return t;
}

QString plano(const QString &t)
{
    if (!Qt::mightBeRichText(t))
        return t.trimmed();
    QTextDocument d;
    d.setHtml(t);
    return d.toPlainText().trimmed();
}

bool esPeligro(const QString &t)
{
    static const QRegularExpression rx(QStringLiteral("papelera|eliminar|borrar|vaciar|descartar|trash|delete|discard"),
                                       QRegularExpression::CaseInsensitiveOption);
    return rx.match(t).hasMatch();
}

bool esPeligroMenu(const QString &t)
{
    // solo las opciones que borran: «Mover a la papelera», «Eliminar», «Borrar», «Vaciar papelera»
    static const QRegularExpression rx(QStringLiteral("^(&?mover a la papelera|&?tirar a la papelera|&?eliminar|&?borrar|&?vaciar (la )?papelera|move to trash|delete|empty trash)"),
                                       QRegularExpression::CaseInsensitiveOption);
    return rx.match(t.section(QLatin1Char('\t'), 0, 0).trimmed()).hasMatch();
}

// Saca el título (en negrita) y el texto de debajo a partir del mensaje original.
void partirTexto(const QString &original, const QString &extra, QString &titulo, QString &sub)
{
    const QString t = original;
    static const QRegularExpression papelera(QStringLiteral("(papelera|trash)"), QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression borrar(QStringLiteral("(permanente|permanently)"), QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression nombre(QStringLiteral("«([^»]+)»|“([^”]+)”|\"([^\"]+)\"|'([^']+)'"));
    static const QRegularExpression cuantos(QStringLiteral("(\\d+)\\s"));
    auto elNombre = [&]() -> QString {
        auto m = nombre.match(t);
        if (!m.hasMatch()) {
            // KIO pone la ruta en otra línea, sin comillas
            const QStringList lineas = t.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
            if (lineas.size() > 1 && lineas.last().contains(QLatin1Char('/')))
                return QFileInfo(lineas.last().trimmed()).fileName();
            return QString();
        }
        QString s;
        for (int i = 1; i <= 4 && s.isEmpty(); ++i) s = m.captured(i);
        return s.contains(QLatin1Char('/')) ? QFileInfo(s).fileName() : s;
    };
    if (papelera.match(t).hasMatch() && !borrar.match(t).hasMatch() && !t.contains(QLatin1String("vaciar"), Qt::CaseInsensitive)) {
        const QString n = elNombre();
        auto c = cuantos.match(t);
        if (!n.isEmpty())
            titulo = QStringLiteral("¿Mover «%1» a la papelera?").arg(n);
        else if (c.hasMatch())
            titulo = QStringLiteral("¿Mover estos %1 elementos a la papelera?").arg(c.captured(1));
        else
            titulo = QStringLiteral("¿Mover a la papelera?");
        sub = QStringLiteral("Podrás sacarlo de la papelera mientras no la vacíes.");
        return;
    }
    if (borrar.match(t).hasMatch()) {
        const QString n = elNombre();
        auto c = cuantos.match(t);
        if (!n.isEmpty())
            titulo = QStringLiteral("¿Borrar «%1» para siempre?").arg(n);
        else if (c.hasMatch())
            titulo = QStringLiteral("¿Borrar estos %1 elementos para siempre?").arg(c.captured(1));
        else
            titulo = QStringLiteral("¿Borrar para siempre?");
        sub = QStringLiteral("No se podrá deshacer.");
        return;
    }
    // Cualquier otro aviso: la primera frase es el título y el resto va debajo.
    static const QRegularExpression frase(QStringLiteral("^(.+?[?.!:])(\\s+|$)"), QRegularExpression::DotMatchesEverythingOption);
    QString s = t;
    s.replace(QLatin1Char('\n'), QLatin1Char(' '));
    auto m = frase.match(s);
    if (m.hasMatch() && m.captured(1).size() < 110) {
        titulo = m.captured(1).trimmed();
        sub = s.mid(m.capturedEnd()).trimmed();
    } else {
        titulo = s.trimmed();
    }
    if (!extra.isEmpty())
        sub = sub.isEmpty() ? extra : sub + QLatin1Char(' ') + extra;
}

class Aurora : public QProxyStyle
{
public:
    explicit Aurora(QStyle *base)
        : QProxyStyle(base)
    {
    }

    // Vista rápida (tecla espacio): solo en el explorador, ver vista.h
    static void vistaRapida()
    {
        static bool hecha = false;
        if (hecha || QCoreApplication::applicationName() != QLatin1String("dolphin"))
            return;
        hecha = true;
        QLibrary b(QLibraryInfo::path(QLibraryInfo::PluginsPath) + QStringLiteral("/aurora/libauroravista.so"));
        if (auto f = reinterpret_cast<void (*)()>(b.resolve("aurora_vista_rapida")))
            f();
    }

    void polish(QWidget *w) override
    {
        QProxyStyle::polish(w);
        vistaRapida();
        menuConAlfa(w);
        if (esAviso(w) && !w->property("auroraAviso").toBool()) {
            w->setProperty("auroraAviso", true);
            // sin barra de título ni marco; fondo transparente para dibujar la tarjeta
            // OJO: el fondo transparente hay que pedirlo ANTES de quitar el marco; quitar el marco
            // vuelve a crear la ventana y así sale ya con transparencia (si no, el borde sale negro)
            w->setAttribute(Qt::WA_TranslucentBackground, true);
            w->setAttribute(Qt::WA_NoSystemBackground, true);
            if (!w->isVisible())
                w->setWindowFlag(Qt::FramelessWindowHint, true);
            // si la ventana nativa ya existía (KDE la crea antes de pulirla) se rehace con canal alfa
            if (QWindow *v = w->windowHandle(); v && !w->isVisible() && !v->format().hasAlpha()) {
                v->destroy();
                QSurfaceFormat f = v->format();
                f.setAlphaBufferSize(8);
                v->setFormat(f);
            }
            w->setAutoFillBackground(false);
            w->installEventFilter(this);
        }
    }

    // Menús: Kvantum los quiere con fondo transparente (esquinas redondas), pero si la ventana
    // nativa ya existía sin canal alfa las esquinas salen en un cuadrado claro. Pasa con el menú
    // de la barra de título de las ventanas, que lo crea KWin. Se rehace con alfa.
    static void menuConAlfa(QWidget *w)
    {
        if (!qobject_cast<QMenu *>(w) || w->isVisible())
            return;
        w->setAttribute(Qt::WA_TranslucentBackground, true);
        if (QWindow *v = w->windowHandle(); v && !v->format().hasAlpha()) {
            v->destroy();
            QSurfaceFormat f = v->format();
            f.setAlphaBufferSize(8);
            v->setFormat(f);
        }
    }

    void polish(QPalette &p) override { QProxyStyle::polish(p); }
    void polish(QApplication *a) override { QProxyStyle::polish(a); }

    void unpolish(QWidget *w) override
    {
        if (w && w->property("auroraAviso").toBool())
            w->removeEventFilter(this);
        QProxyStyle::unpolish(w);
    }

    bool eventFilter(QObject *o, QEvent *e) override
    {
        auto *w = qobject_cast<QWidget *>(o);
        if (!w || !w->property("auroraAviso").toBool())
            return QProxyStyle::eventFilter(o, e);
        switch (e->type()) {
        case QEvent::Show:
            if (!w->property("auroraListo").toBool()) {
                w->setProperty("auroraListo", true);
                preparar(w);
            }
            desenfocar(w);
            break;
        case QEvent::Resize:
            desenfocar(w);
            break;
        case QEvent::Paint: {
            QPainter p(w);
            pintarTarjeta(&p, w);
            return true;
        }
        case QEvent::MouseButtonPress: {
            // sin barra de título: se mueve arrastrando desde la tarjeta
            auto *m = static_cast<QMouseEvent *>(e);
            if (m->button() == Qt::LeftButton && w->windowHandle()) {
                w->windowHandle()->startSystemMove();
                return true;
            }
            break;
        }
        default:
            break;
        }
        return QProxyStyle::eventFilter(o, e);
    }

    void drawControl(ControlElement ce, const QStyleOption *opt, QPainter *p, const QWidget *w) const override
    {
        if (ce == CE_PushButton && w && w->property("auroraBoton").toBool()) {
            pintarBoton(static_cast<const QStyleOptionButton *>(opt), p, w);
            return;
        }
        // en los menús, la opción peligrosa («Mover a la papelera», «Eliminar»...) en rojo, como en la maqueta
        if (ce == CE_MenuItem && w && qobject_cast<const QMenu *>(w)) {
            if (auto *mi = qstyleoption_cast<const QStyleOptionMenuItem *>(opt);
                mi && mi->menuItemType == QStyleOptionMenuItem::Normal && (mi->state & State_Enabled) && esPeligroMenu(mi->text)) {
                // Kvantum coge el color del texto de su tema (no de la paleta), así que se pinta la
                // opción sin el texto y luego el texto aparte, en rojo
                const QColor rojo = oscuro(w) ? QColor(0xff, 0x8f, 0x99) : QColor(0xd3, 0x2a, 0x3c);
                const QString atajo = mi->text.contains(QLatin1Char('\t')) ? mi->text.mid(mi->text.indexOf(QLatin1Char('\t'))) : QString();
                QStyleOptionMenuItem sinTexto(*mi);
                sinTexto.text = atajo.isEmpty() ? QStringLiteral(" ") : QStringLiteral(" ") + atajo;
                sinTexto.icon = QIcon();   // el icono también va en rojo (va con el texto)
                QProxyStyle::drawControl(ce, &sinTexto, p, w);
                // solo letras: la opción sin marcar (sin fondo) con texto, menos la misma sin texto
                const qreal dpr = p->device() ? p->device()->devicePixelRatioF() : 1.0;
                const QRect r = mi->rect;
                auto pintar = [&](const QStyleOptionMenuItem &x) {
                    QImage im((r.size() * dpr), QImage::Format_ARGB32_Premultiplied);
                    im.setDevicePixelRatio(dpr);
                    im.fill(Qt::transparent);
                    QPainter q(&im);
                    QStyleOptionMenuItem y(x);
                    y.rect = QRect(QPoint(0, 0), r.size());
                    y.state &= ~(State_Selected | State_Sunken | State_MouseOver);
                    QProxyStyle::drawControl(ce, &y, &q, w);
                    q.end();
                    return im;
                };
                QImage con = pintar(*mi), sin = pintar(sinTexto);
                for (int yy = 0; yy < con.height(); ++yy) {
                    auto *a = reinterpret_cast<QRgb *>(con.scanLine(yy));
                    const auto *b = reinterpret_cast<const QRgb *>(sin.constScanLine(yy));
                    for (int xx = 0; xx < con.width(); ++xx) {
                        const int al = qMax(0, qAlpha(a[xx]) - qAlpha(b[xx]));
                        a[xx] = qPremultiply(qRgba(rojo.red(), rojo.green(), rojo.blue(), al));
                    }
                }
                p->drawImage(r.topLeft(), con);
                return;
            }
        }
        QProxyStyle::drawControl(ce, opt, p, w);
    }

    void drawPrimitive(PrimitiveElement pe, const QStyleOption *opt, QPainter *p, const QWidget *w) const override
    {
        // sin el recuadro de foco de Kvantum sobre los botones en pastilla
        if (pe == PE_FrameFocusRect && w && w->property("auroraBoton").toBool())
            return;
        QProxyStyle::drawPrimitive(pe, opt, p, w);
    }

private:
    // quita el widget (y los huecos fijos que lo acompañan) de cualquier layout anidado
    static bool quitarDe(QLayout *l, QWidget *w)
    {
        for (int i = 0; i < l->count(); ++i) {
            QLayoutItem *it = l->itemAt(i);
            if (it->widget() == w) {
                delete l->takeAt(i);
                return true;
            }
            if (it->layout() && quitarDe(it->layout(), w))
                return true;
        }
        return false;
    }
    static void sinHuecos(QLayout *l)
    {
        for (int i = l->count() - 1; i >= 0; --i) {
            QLayoutItem *it = l->itemAt(i);
            if (it->spacerItem() && it->spacerItem()->sizeHint().width() > 0 && it->spacerItem()->sizePolicy().horizontalPolicy() == QSizePolicy::Fixed)
                delete l->takeAt(i);
            else if (it->layout())
                sinHuecos(it->layout());
        }
    }

    void preparar(QWidget *w) const
    {
        const bool osc = oscuro(w);

        // 1) quitar el icono y juntar el texto en «título + explicación»
        QLabel *texto = nullptr;
        QString extra;
        const auto etiquetas = w->findChildren<QLabel *>();
        for (QLabel *l : etiquetas) {
            if (!l->isVisibleTo(w) && l->objectName() != QLatin1String("qt_msgbox_informativelabel"))
                continue;
            if (l->objectName() == QLatin1String("qt_msgboxex_icon_label") || !l->pixmap().isNull()) {
                l->hide();
                l->setFixedSize(0, 0);
                if (l->parentWidget() && l->parentWidget()->layout())
                    quitarDe(l->parentWidget()->layout(), l);
                continue;
            }
            if (l->objectName() == QLatin1String("qt_msgbox_informativelabel")) {
                extra = plano(l->text());
                l->hide();
                continue;
            }
            if (!texto && !l->text().isEmpty() && !l->parentWidget()->inherits("KCollapsibleGroupBox"))
                texto = l;
        }
        if (texto) {
            QString titulo, sub;
            partirTexto(plano(texto->text()), extra, titulo, sub);
            const QString c1 = osc ? QStringLiteral("#f4f3fa") : QStringLiteral("#1b1a22");
            const QString c2 = osc ? QStringLiteral("#a9a6bb") : QStringLiteral("#5f5d69");
            QString html = QStringLiteral("<div style=\"font-size:17px; font-weight:600; color:%1\">%2</div>")
                               .arg(c1, titulo.toHtmlEscaped());
            if (!sub.isEmpty())
                html += QStringLiteral("<div style=\"margin-top:7px; font-size:14px; color:%1; line-height:135%\">%2</div>")
                            .arg(c2, sub.toHtmlEscaped());
            texto->setTextFormat(Qt::RichText);
            texto->setText(html);
            texto->setWordWrap(true);
            texto->setFixedWidth(ANCHO);
            texto->setAlignment(Qt::AlignLeft | Qt::AlignTop);
            texto->setTextInteractionFlags(Qt::NoTextInteraction);
            texto->setContentsMargins(0, 0, 0, 0);
            texto->setMinimumHeight(texto->heightForWidth(ANCHO));
            // que el texto no quede desplazado por el hueco del icono
            if (texto->parentWidget()->layout())
                sinHuecos(texto->parentWidget()->layout());
            texto->setIndent(0);
            texto->setMargin(0);
            // QMessageBox va en rejilla (con la columna del icono): se cambia por una columna simple
            if (w->inherits("QMessageBox") && qobject_cast<QGridLayout *>(w->layout())) {
                QWidget *caja = w->findChild<QDialogButtonBox *>();
                QList<QWidget *> resto;
                for (QWidget *x : w->findChildren<QWidget *>(Qt::FindDirectChildrenOnly))
                    if (x != texto && x != caja && !x->isHidden() && x->objectName() != QLatin1String("qt_msgboxex_icon_label"))
                        resto << x;
                delete w->layout();
                auto *v = new QVBoxLayout(w);
                v->addWidget(texto);
                for (QWidget *x : resto) v->addWidget(x);
                if (caja) v->addWidget(caja);
            }
            for (QLayout *l : w->findChildren<QLayout *>()) {
                l->setContentsMargins(0, 0, 0, 0);
                if (l->spacing() > 0)
                    l->setSpacing(0);
            }
        }

        if (texto && texto->text().contains(QLatin1String("a la papelera?")))
            for (QListWidget *lista : w->findChildren<QListWidget *>())
                lista->hide();

        // 2) márgenes de la tarjeta (más el borde transparente de la sombra)
        if (QLayout *l = w->layout()) {
            l->setContentsMargins(SOMBRA + 24, SOMBRA - 6 + 22, SOMBRA + 24, SOMBRA + 6 + 22);
            l->setSpacing(20);
        }
        for (QCheckBox *c : w->findChildren<QCheckBox *>()) {
            QPalette pal = c->palette();
            pal.setColor(QPalette::WindowText, osc ? QColor(0xa9, 0xa6, 0xbb) : QColor(0x5f, 0x5d, 0x69));
            c->setPalette(pal);
        }

        // 3) botones: Cancelar a la izquierda, la acción a la derecha, mismo ancho, en pastilla
        if (auto *caja = w->findChild<QDialogButtonBox *>()) {
            QList<QAbstractButton *> botones = caja->buttons();
            QList<QAbstractButton *> orden;
            for (QAbstractButton *b : botones) {
                const auto rol = caja->buttonRole(b);
                if (rol == QDialogButtonBox::RejectRole || rol == QDialogButtonBox::NoRole)
                    orden.prepend(b);
            }
            for (QAbstractButton *b : botones)
                if (!orden.contains(b))
                    orden.append(b);
            if (auto *lay = qobject_cast<QBoxLayout *>(caja->layout())) {
                while (QLayoutItem *it = lay->takeAt(0))
                    delete it;
                lay->setSpacing(12);
                lay->setContentsMargins(0, 0, 0, 0);
                for (QAbstractButton *b : orden)
                    if (b->isVisibleTo(caja) || !b->isHidden())
                        lay->addWidget(b, 1);
            }
            for (QAbstractButton *b : orden) {
                b->setProperty("auroraBoton", true);
                const bool peligro = caja->buttonRole(b) != QDialogButtonBox::RejectRole && esPeligro(sinAtajo(b->text()));
                b->setProperty("auroraPeligro", peligro);
                b->setAttribute(Qt::WA_Hover, true);
                b->setFixedHeight(42);
                b->setFixedWidth(orden.size() > 1 ? (ANCHO - 12 * (orden.size() - 1)) / orden.size() : ANCHO);
                QFont f = b->font();
                f.setPixelSize(15);
                f.setWeight(peligro ? QFont::DemiBold : QFont::Medium);
                b->setFont(f);
                if (auto *pb = qobject_cast<QPushButton *>(b))
                    pb->setAutoDefault(false);
            }
        }
        w->adjustSize();
        w->setFixedSize(w->sizeHint());
        // QMessageBox recalcula su tamaño al mostrarse: se vuelve a ajustar justo después
        if (w->inherits("QMessageBox")) {
            QPointer<QWidget> p(w);
            QMetaObject::invokeMethod(w, [p] {
                if (!p) return;
                p->setMinimumSize(0, 0);
                p->setMaximumSize(QWIDGETSIZE_MAX, QWIDGETSIZE_MAX);
                if (p->layout()) p->layout()->activate();
                p->setFixedSize(p->sizeHint());
            }, Qt::QueuedConnection);
        }
    }

    void desenfocar(QWidget *w) const
    {
#ifdef CON_DESENFOQUE
        if (QWindow *v = w->windowHandle()) {
            const QPolygon pol = forma(tarjeta(w), RADIO).toFillPolygon().toPolygon();
            KWindowEffects::enableBlurBehind(v, true, QRegion(pol));
        }
#else
        Q_UNUSED(w)
#endif
    }

    static bool hayDesenfoque()
    {
#ifdef CON_DESENFOQUE
        if (qEnvironmentVariableIsSet("AURORA_CRISTAL"))   // solo para pruebas
            return true;
        return KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
#else
        return false;
#endif
    }

    void pintarTarjeta(QPainter *p, const QWidget *w) const
    {
        const bool osc = oscuro(w);
        p->setRenderHint(QPainter::Antialiasing, true);
        p->setCompositionMode(QPainter::CompositionMode_Source);
        p->fillRect(w->rect(), Qt::transparent);
        p->setCompositionMode(QPainter::CompositionMode_SourceOver);
        const QRectF r = tarjeta(w);

        // sombra suave (capas cada vez más grandes y más flojas)
        p->setPen(Qt::NoPen);
        for (int i = SOMBRA - 4; i >= 1; i -= 1) {
            const qreal k = 1.0 - qreal(i) / SOMBRA;
            const qreal a = (osc ? 0.022 : 0.010) * k * k;
            p->setBrush(QColor(10, 8, 30, int(255 * a + 0.5)));
            p->drawPath(forma(r.adjusted(-i, -i + 8, i, i + 8), RADIO + i));
        }

        // cristal: relleno translúcido (KWin desenfoca lo de detrás)
        const QPainterPath t = forma(r, RADIO);
        // sin desenfoque (máquina virtual, sin gráfica) va casi maciza para que se lea bien
        const qreal alfa = hayDesenfoque() ? (osc ? 0.80 : 0.76) : 0.97;
        p->setBrush(osc ? QColor::fromRgbF(0.15, 0.145, 0.24, alfa) : QColor::fromRgbF(0.975, 0.972, 0.99, alfa));
        p->drawPath(t);

        // brillo de cristal arriba
        QLinearGradient g(r.topLeft(), r.bottomLeft());
        g.setColorAt(0.0, QColor(255, 255, 255, osc ? 30 : 120));
        g.setColorAt(0.45, QColor(255, 255, 255, 0));
        p->setBrush(g);
        p->drawPath(t);

        // borde: línea blanca de cristal
        QLinearGradient b(r.topLeft(), r.bottomLeft());
        b.setColorAt(0.0, QColor(255, 255, 255, osc ? 60 : 245));
        b.setColorAt(1.0, QColor(255, 255, 255, osc ? 22 : 150));
        p->setBrush(Qt::NoBrush);
        p->setPen(QPen(QBrush(b), 1.4));
        p->drawPath(forma(r.adjusted(0.7, 0.7, -0.7, -0.7), RADIO - 0.7));
        p->setPen(QPen(osc ? QColor(0, 0, 0, 70) : QColor(20, 16, 50, 26), 1.0));
        p->drawPath(forma(r.adjusted(-0.5, -0.5, 0.5, 0.5), RADIO + 0.5));
    }

    void pintarBoton(const QStyleOptionButton *o, QPainter *p, const QWidget *w) const
    {
        const bool osc = oscuro(w);
        const bool peligro = w->property("auroraPeligro").toBool();
        const bool encima = o->state & State_MouseOver;
        const bool pulsado = o->state & (State_Sunken | State_On);
        const bool foco = (o->state & State_HasFocus) && (o->state & State_KeyboardFocusChange);
        p->save();
        p->setRenderHint(QPainter::Antialiasing, true);
        const QRectF r = QRectF(o->rect).adjusted(0.75, 0.75, -0.75, -0.75);
        const qreal rad = r.height() / 2;
        QColor relleno, borde, texto;
        if (peligro) {
            relleno = QColor(239, 68, 68, int(255 * (pulsado ? 0.30 : encima ? 0.22 : 0.15)));
            borde = QColor(239, 68, 68, int(255 * 0.36));
            texto = osc ? QColor(0xff, 0x8f, 0x99) : QColor(0xd3, 0x2a, 0x3c);
        } else if (osc) {
            relleno = QColor(255, 255, 255, int(255 * (pulsado ? 0.20 : encima ? 0.15 : 0.10)));
            borde = QColor(255, 255, 255, 36);
            texto = QColor(0xf4, 0xf3, 0xfa);
        } else {
            relleno = pulsado ? QColor(232, 231, 240) : encima ? QColor(246, 245, 250) : QColor(255, 255, 255, 250);
            borde = QColor(20, 16, 50, 26);
            texto = QColor(0x1b, 0x1a, 0x22);
        }
        p->setPen(QPen(borde, 1.0));
        p->setBrush(relleno);
        p->drawRoundedRect(r, rad, rad);
        if (!peligro && !osc) {   // sombrita blanca debajo, como en la maqueta
            p->setPen(QPen(QColor(20, 16, 50, 12), 1.0));
            p->setBrush(Qt::NoBrush);
            p->drawRoundedRect(r.adjusted(0, 1, 0, 1), rad, rad);
        }
        if (foco) {
            p->setPen(QPen(QColor(139, 92, 255, 200), 2.0));
            p->setBrush(Qt::NoBrush);
            p->drawRoundedRect(r.adjusted(-1.5, -1.5, 1.5, 1.5), rad + 1.5, rad + 1.5);
        }
        p->setPen(texto);
        p->setFont(w->font());
        p->drawText(r, Qt::AlignCenter | Qt::TextHideMnemonic, o->text);
        p->restore();
    }
};

QStyle *base(const char *nombre)
{
    QStyle *s = QStyleFactory::create(QString::fromLatin1(nombre));
    if (!s)
        s = QStyleFactory::create(QStringLiteral("breeze"));
    if (!s)
        s = QStyleFactory::create(QStringLiteral("fusion"));
    return s;
}

} // namespace

class AuroraPlugin : public QStylePlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "aurora.json")
public:
    QStyle *create(const QString &clave) override
    {
        const QString k = clave.toLower();
        if (k == QLatin1String("aurora"))
            return new Aurora(base("kvantum"));
        if (k == QLatin1String("aurora-dark"))
            return new Aurora(base("kvantum-dark"));
        return nullptr;
    }
};

#include "aurora.moc"
