#include "vista.h"

#include <KFileItem>

#include <QAbstractScrollArea>
#include <QApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QGraphicsObject>
#include <QGraphicsScene>
#include <QGraphicsView>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QKeyEvent>

#include <dlfcn.h>

namespace {
const QString SERVICIO = QStringLiteral("org.aurora.Vista");
const QString OBJETO = QStringLiteral("/Vista");

// Funciones públicas de Dolphin. Se buscan por su nombre al usarlas (no se compila contra Dolphin):
// si una versión nueva las cambiara, el espacio vuelve a hacer lo de siempre y no se rompe nada.
template<typename F>
F deDolphin(const char *nombre)
{
    return reinterpret_cast<F>(dlsym(RTLD_DEFAULT, nombre));
}
using Elegidos = KFileItemList (*)(const void *);
using Pregunta = bool (*)(const void *);

Elegidos elegidosDe()
{
    static const auto f = deDolphin<Elegidos>("_ZNK11DolphinView13selectedItemsEv");
    return f;
}
}

VistaRapida::VistaRapida(QObject *padre)
    : QObject(padre)
{
    m_seguir.setSingleShot(true);
    m_seguir.setInterval(15);
    connect(&m_seguir, &QTimer::timeout, this, [this] {
        if (m_abierta) {
            const QStringList l = elegidos();
            if (!l.isEmpty() && l != m_ultimos) {
                m_i = 0;
                enviar(QStringLiteral("Ver"), true);
            }
        }
    });
    QDBusConnection::sessionBus().connect(SERVICIO, OBJETO, SERVICIO, QStringLiteral("Abierta"),
                                          this, SLOT(alAbrirse(bool)));
    qApp->installEventFilter(this);
}

void VistaRapida::alAbrirse(bool abierta)
{
    m_abierta = abierta;
}

QStringList VistaRapida::elegidos() const
{
    // la lista está dentro de un DolphinView
    QWidget *v = m_lista;
    while (v && !v->inherits("DolphinView"))
        v = v->parentWidget();
    QStringList r;
    if (!v || !elegidosDe())
        return r;
    const KFileItemList l = elegidosDe()(static_cast<const void *>(v));
    for (const KFileItem &i : l) {
        const QString ruta = i.localPath();
        if (!ruta.isEmpty())
            r << ruta;
    }
    return r;
}

// Dónde está el icono elegido, dentro de la ventana
QRect VistaRapida::icono() const
{
    static const auto actual = deDolphin<Pregunta>("_ZNK15KItemListWidget9isCurrentEv");
    if (!m_lista || !actual)
        return {};
    const auto vistas = m_lista->findChildren<QGraphicsView *>();
    for (QGraphicsView *g : vistas) {
        if (!g->scene())
            continue;
        const auto items = g->items(g->viewport()->rect());
        for (QGraphicsItem *it : items) {
            QGraphicsObject *ob = it->toGraphicsObject();
            if (!ob || !ob->inherits("KItemListWidget") || !actual(static_cast<const void *>(ob)))
                continue;
            QRect r = g->mapFromScene(ob->sceneBoundingRect()).boundingRect();
            const int lado = qMin(r.width(), r.height());
            // en cuadrícula el icono va arriba; en lista, a la izquierda
            r = r.height() > r.width() * 0.6 ? QRect(r.x() + (r.width() - lado) / 2, r.y(), lado, qRound(lado * 0.8))
                                             : QRect(r.x(), r.y(), lado, lado);
            return QRect(g->viewport()->mapTo(m_lista->window(), r.topLeft()), r.size());
        }
    }
    return {};
}

void VistaRapida::enviar(const QString &metodo, bool conArchivos)
{
    QDBusMessage m = QDBusMessage::createMethodCall(SERVICIO, OBJETO, SERVICIO, metodo);
    if (conArchivos) {
        m_ultimos = elegidos();
        if (m_ultimos.isEmpty())
            return;
        QJsonObject o{{QStringLiteral("archivos"), QJsonArray::fromStringList(m_ultimos)}, {QStringLiteral("i"), m_i}};
        const QRect r = icono();
        if (r.isValid())
            o[QStringLiteral("icono")] = QJsonArray{r.x(), r.y(), r.width(), r.height()};
        m << QString::fromUtf8(QJsonDocument(o).toJson(QJsonDocument::Compact));
    }
    QDBusConnection::sessionBus().asyncCall(m);
}

bool VistaRapida::eventFilter(QObject *o, QEvent *e)
{
    switch (e->type()) {
    case QEvent::ShortcutOverride:
    case QEvent::KeyPress: {
        auto *w = qobject_cast<QWidget *>(o);
        if (!w || !w->inherits("KItemListContainer") || !elegidosDe())
            break;
        auto *k = static_cast<QKeyEvent *>(e);
        const bool pulsada = e->type() == QEvent::KeyPress;
        m_lista = static_cast<QAbstractScrollArea *>(w);
        const bool solo = !(k->modifiers() & ~Qt::KeypadModifier);
        if (solo && k->key() == Qt::Key_Space) {
            if (m_escribiendo.isValid() && m_escribiendo.elapsed() < 1000)
                break;
            if (!m_abierta && elegidos().isEmpty())
                break;
            k->accept();            // que no lo coja el atajo «modo selección» de Dolphin
            if (pulsada && !k->isAutoRepeat()) {
                m_i = 0;
                m_abierta ? enviar(QStringLiteral("Cerrar"), false) : enviar(QStringLiteral("Ver"), true);
            }
            return true;
        }
        if (m_abierta && solo && k->key() == Qt::Key_Escape) {
            k->accept();
            if (pulsada)
                enviar(QStringLiteral("Cerrar"), false);
            return true;
        }
        // varios elegidos: las flechas pasan de uno a otro sin perder la selección
        if (m_abierta && solo && m_ultimos.size() > 1 && (k->key() == Qt::Key_Left || k->key() == Qt::Key_Right)) {
            k->accept();
            if (pulsada) {
                const int n = m_ultimos.size();
                m_i = (m_i + (k->key() == Qt::Key_Right ? 1 : n - 1)) % n;
                enviar(QStringLiteral("Ver"), true);
            }
            return true;
        }
        if (pulsada) {
            if (!k->text().isEmpty() && k->text().at(0).isPrint())
                m_escribiendo.start();
            if (m_abierta)
                m_seguir.start();
        }
        break;
    }
    case QEvent::MouseButtonRelease:
        if (m_abierta)
            m_seguir.start();
        break;
    case QEvent::WindowDeactivate:
        // al cambiar de ventana no se queda flotando encima de otra
        if (m_abierta && m_lista && o == m_lista->window())
            enviar(QStringLiteral("Cerrar"), false);
        break;
    default:
        break;
    }
    return false;
}
