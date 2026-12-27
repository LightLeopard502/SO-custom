// Puerta de la vista rápida: el estilo «aurora» carga esta biblioteca solo dentro del explorador.
#include "vista.h"
#include <QCoreApplication>

extern "C" Q_DECL_EXPORT void aurora_vista_rapida()
{
    new VistaRapida(qApp);
}
