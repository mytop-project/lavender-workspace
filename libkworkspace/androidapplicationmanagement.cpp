// SPDX-License-Identifier: LGPL-2.0-or-later
#include "androidapplicationmanagement_p.h"

#include <QRegularExpression>

namespace KWorkSpace::AndroidApplicationManagement
{
AndroidApplicationIdentity resolveDesktop(const QString &storageId, bool androidMarker, const QString &profile, const QString &windowClass)
{
    if (!androidMarker || !storageId.endsWith(QLatin1String(".desktop"))) {
        return {};
    }
    // Match ATL profile.c valid_id/atl_profile_app_id and Android Apps Backend::validPackage.
    static const QRegularExpression profilePattern(QStringLiteral(R"(\A[a-z][a-z0-9-]{0,31}\z)"));
    static const QRegularExpression packagePattern(QStringLiteral(R"(\A[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+\z)"));
    const auto profileId = profile.isEmpty() ? QStringLiteral("personal") : profile;
    if (!profilePattern.match(profileId).hasMatch()) {
        return {};
    }
    const auto launcherId = storageId.chopped(8);
    if (launcherId != windowClass) {
        return {};
    }
    QString package = launcherId;
    if (profileId != QLatin1String("personal")) {
        QString suffix = QStringLiteral(".p_") + profileId;
        suffix.replace(QLatin1Char('-'), QLatin1Char('_'));
        if (!package.endsWith(suffix)) {
            return {};
        }
        package.chop(suffix.size());
    }
    if (package.size() > 247 || !packagePattern.match(package).hasMatch()) {
        return {};
    }
    return {storageId, package, profileId};
}

bool advertisesAppLink(const QJsonObject &metadata)
{
    return metadata.value(QStringLiteral("X-Rainbow-Android-AppLink")).toBool(false);
}

bool listsAndroidAppsModule(const QByteArray &output)
{
    // Settings --list prints the exact module ID, then its description separated by spaces.
    for (const auto &line : output.split('\n')) {
        const auto words = line.simplified().split(' ');
        if (!words.isEmpty() && words.first() == "kcm_rainbow_android_apps") {
            return true;
        }
    }
    return false;
}

bool advertisesStandaloneProfile(const QByteArray &output)
{
    // The installed native Android Apps executable advertises its actual CLI contract.
    for (const auto &line : output.split('\n')) {
        const auto words = line.simplified().split(' ');
        if (words.size() >= 2 && words[0] == "--profile" && words[1] == "<profile>") {
            return true;
        }
    }
    return false;
}

QStringList appInfoArguments(const AndroidApplicationIdentity &identity)
{
    // Validate the whole typed value, not user-supplied command syntax or an inferred profile.
    const auto windowClass = identity.storageId.chopped(8);
    if (!identity.isValid() || resolveDesktop(identity.storageId, true, identity.profileId, windowClass) != identity) {
        return {};
    }
    return {QStringLiteral("kcm_rainbow_android_apps"), QStringLiteral("--args"), identity.profileId + QLatin1Char(' ') + identity.packageName};
}
QStringList standaloneAppInfoArguments(const AndroidApplicationIdentity &identity)
{
    if (appInfoArguments(identity).isEmpty()) {
        return {};
    }
    return {QStringLiteral("--profile"), identity.profileId, QStringLiteral("--app"), identity.packageName};
}
}
