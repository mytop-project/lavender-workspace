// SPDX-License-Identifier: GPL-2.0-or-later
#include "flatpakmanagement_p.h"

#include <QDir>
#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>

namespace KWorkSpace::FlatpakManagement
{
bool validRef(const QString &ref)
{
    // Flatpak refs are case-sensitive. Never interpret arbitrary metadata as command arguments.
    static const QRegularExpression pattern(QStringLiteral(
        R"(^app/([A-Za-z_][A-Za-z0-9_]*\.){2,}[A-Za-z_][A-Za-z0-9_-]*/[A-Za-z0-9_-]+/[A-Za-z0-9_-][A-Za-z0-9._-]*\z)"));
    return pattern.match(ref).hasMatch();
}

bool validInstallation(const QString &installation)
{
    static const QRegularExpression pattern(QStringLiteral(R"(^[A-Za-z0-9][A-Za-z0-9_.-]*\z)"));
    return pattern.match(installation).hasMatch();
}

Deployment exportedDeployment(const QString &entryPath, const QString &flatpakId)
{
    if (flatpakId.isEmpty()) {
        return {};
    }
    const QFileInfo entry(entryPath);
    const QString canonical = entry.canonicalFilePath();
    const auto parts = canonical.split(QLatin1Char('/'));
    const auto n = parts.size();
    // Installation/app/ID/ARCH/BRANCH/COMMIT/export/share/applications/FILE.desktop.
    static const QRegularExpression commit(QStringLiteral(R"(^[0-9a-f]{64}\z)"));
    if (n < 10 || parts[n - 9] != QLatin1String("app") || parts[n - 8] != flatpakId || !commit.match(parts[n - 5]).hasMatch()
        || parts[n - 4] != QLatin1String("export") || parts[n - 3] != QLatin1String("share") || parts[n - 2] != QLatin1String("applications")
        || !parts.last().endsWith(QLatin1String(".desktop"))) {
        return {};
    }
    const auto installation = parts.mid(0, n - 9).join(QLatin1Char('/'));
    const QFileInfo exported(installation + QStringLiteral("/exports/share/applications/") + parts.last());
    // Require a current export from that same installation. Stale deployment paths are rejected.
    if (!exported.isSymLink() || exported.canonicalFilePath() != canonical
        || (entry.absoluteFilePath() != exported.absoluteFilePath() && entry.absoluteFilePath() != canonical)) {
        return {};
    }
    const auto ref = QStringLiteral("app/") + parts.mid(n - 8, 3).join(QLatin1Char('/'));
    if (!validRef(ref)) {
        return {};
    }
    return {ref, parts.mid(0, n - 4).join(QLatin1Char('/'))};
}

QString exportedRef(const QString &entryPath, const QString &flatpakId)
{
    return exportedDeployment(entryPath, flatpakId).ref;
}

QStringList installationsOf(const QString &ref, const QByteArray &inventory)
{
    QStringList installations;
    if (!validRef(ref)) {
        return installations;
    }
    for (const auto &line : inventory.split('\n')) {
        const auto columns = line.split('\t');
        if (columns.size() != 2 || columns[1].trimmed().isEmpty()) {
            continue;
        }
        const QString installed = QString::fromUtf8(columns[0]).trimmed();
        if (installed == ref || QStringLiteral("app/") + installed == ref) {
            installations << QString::fromUtf8(columns[1]).trimmed();
        }
    }
    return installations;
}

QString uniqueInstallation(const QString &ref, const QByteArray &inventory)
{
    // The same ref in two installations is ambiguous: the software center and the permissions
    // module receive only the ref, so neither could be told which one was meant.
    const auto installations = installationsOf(ref, inventory);
    return installations.size() == 1 && validInstallation(installations.first()) ? installations.first() : QString{};
}

bool uniquelyInstalled(const QString &ref, const QByteArray &inventory)
{
    return !uniqueInstallation(ref, inventory).isEmpty();
}

QStringList infoArguments(const QString &ref, const QString &installation)
{
    if (!validRef(ref) || !validInstallation(installation)) {
        return {};
    }
    const auto parts = ref.split(QLatin1Char('/')); // app, ID, ARCH, BRANCH
    QStringList arguments{QStringLiteral("info"), QStringLiteral("--show-location")};
    if (installation == QLatin1String("user")) {
        arguments << QStringLiteral("--user");
    } else if (installation == QLatin1String("system")) {
        arguments << QStringLiteral("--system");
    } else {
        arguments << QStringLiteral("--installation=") + installation;
    }
    arguments << QStringLiteral("--arch=") + parts[2] << QStringLiteral("--") << parts[1] + QStringLiteral("//") + parts[3];
    return arguments;
}

bool locationMatches(const QByteArray &infoOutput, const QString &deploymentPath)
{
    const QString location = QString::fromUtf8(infoOutput).trimmed();
    if (location.isEmpty() || deploymentPath.isEmpty() || !QDir::isAbsolutePath(location)) {
        return false;
    }
    const QString canonical = QFileInfo(location).canonicalFilePath();
    return !canonical.isEmpty() && canonical == deploymentPath;
}

namespace
{
// Local native flatpak only, bounded to keep launcher actions responsive.
bool runFlatpak(const QStringList &arguments, QByteArray *output)
{
    const QString executable = QStandardPaths::findExecutable(QStringLiteral("flatpak"));
    if (executable.isEmpty()) {
        return false;
    }
    QProcess process;
    process.setProgram(executable);
    process.setArguments(arguments);
    process.start();
    if (!process.waitForStarted(100) || !process.waitForFinished(500)) {
        if (process.state() != QProcess::NotRunning) {
            process.kill();
            process.waitForFinished(100);
        }
        return false;
    }
    if (process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0) {
        return false;
    }
    *output = process.readAllStandardOutput();
    return true;
}
}

InstalledDeployment installedDeployment(const QString &entryPath, const QString &flatpakId)
{
    const Deployment exported = exportedDeployment(entryPath, flatpakId);
    if (!exported.isValid()) {
        return {};
    }
    QByteArray inventory;
    if (!runFlatpak({QStringLiteral("list"), QStringLiteral("--app"), QStringLiteral("--columns=ref:f,installation:f")}, &inventory)) {
        return {};
    }
    const QString installation = uniqueInstallation(exported.ref, inventory);
    if (installation.isEmpty()) {
        return {};
    }
    // The installation that owns the ref must report exactly the deployment that is exported.
    QByteArray location;
    if (!runFlatpak(infoArguments(exported.ref, installation), &location) || !locationMatches(location, exported.deploymentPath)) {
        return {};
    }
    return {exported.ref, installation, exported.deploymentPath};
}

QString installedRef(const QString &entryPath, const QString &flatpakId)
{
    return installedDeployment(entryPath, flatpakId).ref;
}

QUrl appstreamUrl(const QStringList &componentIds)
{
    QStringList unique = componentIds;
    unique.removeDuplicates();
    static const QRegularExpression id(QStringLiteral(R"(^[A-Za-z0-9._-]+\z)"));
    if (unique.size() != 1 || !id.match(unique.first()).hasMatch()) {
        return {};
    }
    // The opaque AppStream URI preserves case, unlike a hierarchical URL hostname.
    return QUrl(QStringLiteral("appstream:") + unique.first());
}

QUrl flatpakUrl(const QString &ref)
{
    return validRef(ref) ? QUrl(QStringLiteral("flatpak:") + ref) : QUrl{};
}

QStringList permissionArguments(const QString &ref)
{
    return validRef(ref) ? QStringList{QStringLiteral("kcm_app-permissions"), QStringLiteral("--args"), ref} : QStringList{};
}
}
