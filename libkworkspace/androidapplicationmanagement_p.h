// SPDX-License-Identifier: LGPL-2.0-or-later
#pragma once

#include "applicationmanagement.h"
#include <QByteArray>
#include <QStringList>
#include <QJsonObject>

namespace KWorkSpace::AndroidApplicationManagement
{
AndroidApplicationIdentity resolveDesktop(const QString &storageId, bool androidMarker, const QString &profile, const QString &windowClass);
bool advertisesAppLink(const QJsonObject &metadata);
bool listsAndroidAppsModule(const QByteArray &output);
bool advertisesStandaloneProfile(const QByteArray &output);
QStringList appInfoArguments(const AndroidApplicationIdentity &identity);
QStringList standaloneAppInfoArguments(const AndroidApplicationIdentity &identity);
}
