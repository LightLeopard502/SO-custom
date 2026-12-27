// Vista rápida: en el explorador (Dolphin), la tecla espacio enseña el archivo elegido sin abrirlo.
//
// El estilo ya está cargado dentro de Dolphin, así que aquí se escucha el espacio en la lista de
// archivos y se avisa al programa «aurora-vista» por D-Bus. Dolphin conserva el teclado: las
// flechas siguen cambiando de archivo y la vista va detrás.
#pragma once
#include <QObject>
#include <QPointer>
#include <QTimer>
#include <QElapsedTimer>

class QAbstractScrollArea;

class VistaRapida : public QObject
{
    Q_OBJECT
public:
    explicit VistaRapida(QObject *padre);
    bool eventFilter(QObject *o, QEvent *e) override;

private Q_SLOTS:
    void alAbrirse(bool abierta);

private:
    void enviar(const QString &metodo, bool conArchivos);
    QStringList elegidos() const;
    QRect icono() const;

    QPointer<QAbstractScrollArea> m_lista;
    QStringList m_ultimos;
    QTimer m_seguir;
    QElapsedTimer m_escribiendo;    // «mi foto»: buscando por nombre, el espacio es una letra más
    int m_i = 0;
    bool m_abierta = false;
};
