// SPDX-License-Identifier: GPL-2.0-or-later
#include "flatpakmanagement.h"

#include <QDir>
#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>

namespace Kicker::FlatpakManagement
{
namespace
{
bool validRef(const QString &ref)
{
    // Flatpak refs are case-sensitive. Never interpret arbitrary metadata as command arguments.
    static const QRegularExpression pattern(QStringLiteral(
        R"(^app/([A-Za-z_][A-Za-z0-9_]*\.){2,}[A-Za-z_][A-Za-z0-9_-]*/[A-Za-z0-9_-]+/[A-Za-z0-9_-][A-Za-z0-9._-]*\z)"));
    return pattern.match(ref).hasMatch();
}
}

QString exportedRef(const QString &entryPath, const QString &flatpakId)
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
    if (n < 10 || parts[n - 9] != QLatin1String("app")
        || parts[n - 8] != flatpakId || !commit.match(parts[n - 5]).hasMatch()
        || parts[n - 4] != QLatin1String("export") || parts[n - 3] != QLatin1String("share")
        || parts[n - 2] != QLatin1String("applications") || !parts.last().endsWith(QLatin1String(".desktop"))) {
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
    return validRef(ref) ? ref : QString{};
}

bool uniquelyInstalled(const QString &ref, const QByteArray &inventory)
{
    if (!validRef(ref)) {
        return false;
    }
    int count = 0;
    for (const auto &line : inventory.split('\n')) {
        const auto columns = line.split('\t');
        if (columns.size() != 2 || columns[1].trimmed().isEmpty()) {
            continue;
        }
        const QString installed = QString::fromUtf8(columns[0]).trimmed();
        if (installed == ref || QStringLiteral("app/") + installed == ref) {
            ++count;
        }
    }
    // The stock permissions KCM receives only the ref, not the installation.
    return count == 1;
}

QString installedRef(const QString &entryPath, const QString &flatpakId)
{
    const QString ref = exportedRef(entryPath, flatpakId);
    const QString executable = QStandardPaths::findExecutable(QStringLiteral("flatpak"));
    if (ref.isEmpty() || executable.isEmpty()) {
        return {};
    }
    QProcess process;
    process.setProgram(executable);
    process.setArguments({QStringLiteral("list"), QStringLiteral("--app"), QStringLiteral("--columns=ref:f,installation:f")});
    process.start();
    // Local installed inventory only, bounded to keep launcher actions responsive.
    if (!process.waitForStarted(100) || !process.waitForFinished(500)) {
        if (process.state() != QProcess::NotRunning) {
            process.kill();
            process.waitForFinished(100);
        }
        return {};
    }
    if (process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0) {
        return {};
    }
    return uniquelyInstalled(ref, process.readAllStandardOutput()) ? ref : QString{};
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
