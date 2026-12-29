/*
    SPDX-FileCopyrightText: 2021 Vlad Zahorodnii <vlad.zahorodnii@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "vidrio.h"

namespace KWin
{

KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(VidrioEffect,
                                      "metadata.json",
                                      return VidrioEffect::supported();
                                      ,
                                      return VidrioEffect::enabledByDefault();)

} // namespace KWin

#include "main.moc"
