// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QString>
#include <QStringList>
#include <QUrl>

namespace Kicker::FlatpakManagement
{
// Resolve only actual Flatpak desktop exports, not copied or locally edited launchers.
QString exportedRef(const QString &entryPath, const QString &flatpakId);
bool uniquelyInstalled(const QString &ref, const QByteArray &inventory);
QString installedRef(const QString &entryPath, const QString &flatpakId);
QUrl appstreamUrl(const QStringList &componentIds);
QUrl flatpakUrl(const QString &ref);
QStringList permissionArguments(const QString &ref);
}
