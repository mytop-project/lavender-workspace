// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

// Private to libkworkspace. Not installed.

#include <QByteArray>
#include <QString>
#include <QStringList>
#include <QUrl>

namespace KWorkSpace::FlatpakManagement
{
// One exact, currently exported Flatpak deployment.
struct Deployment {
    QString ref; // app/ID/ARCH/BRANCH
    QString deploymentPath; // canonical .../app/ID/ARCH/BRANCH/COMMIT
    bool isValid() const
    {
        return !ref.isEmpty() && !deploymentPath.isEmpty();
    }
};

// One deployment that was also confirmed with the native flatpak tool.
struct InstalledDeployment {
    QString ref;
    QString installation; // "user", "system" or an additional installation name
    QString deploymentPath; // canonical
    bool isValid() const
    {
        return !ref.isEmpty() && !installation.isEmpty() && !deploymentPath.isEmpty();
    }
};

bool validRef(const QString &ref);
bool validInstallation(const QString &installation);

// Resolve only actual Flatpak desktop exports, not copied or locally edited launchers.
Deployment exportedDeployment(const QString &entryPath, const QString &flatpakId);
QString exportedRef(const QString &entryPath, const QString &flatpakId);

// Inventory is the output of `flatpak list --app --columns=ref:f,installation:f`.
// Installation names of every row for the ref; exactly one means the ref is unambiguous.
QStringList installationsOf(const QString &ref, const QByteArray &inventory);
QString uniqueInstallation(const QString &ref, const QByteArray &inventory);
bool uniquelyInstalled(const QString &ref, const QByteArray &inventory);

// Native `flatpak info --show-location` for exactly one installation and ref.
QStringList infoArguments(const QString &ref, const QString &installation);
// True only if the location the native tool reports is the very deployment that is exported.
bool locationMatches(const QByteArray &infoOutput, const QString &deploymentPath);

// Bounded local native processes (inventory and location only). Empty result means not resolved.
InstalledDeployment installedDeployment(const QString &entryPath, const QString &flatpakId);
QString installedRef(const QString &entryPath, const QString &flatpakId);

QUrl appstreamUrl(const QStringList &componentIds);
QUrl flatpakUrl(const QString &ref);
QStringList permissionArguments(const QString &ref);
}
