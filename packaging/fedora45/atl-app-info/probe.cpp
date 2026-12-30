// SPDX-License-Identifier: LGPL-2.0-or-later
#include <applicationmanagement.h>
#include <QCoreApplication>
#include <QDebug>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    const auto args = app.arguments();
    if (args.size() != 3) {
        return 1;
    }
    const auto mode = args.at(1);
    const auto expectedProfile = args.at(2);
    const QString storageId = QStringLiteral("org.example.App.p_work.desktop");
    const auto identity = KWorkSpace::resolveAndroidApplicationIdentity(storageId);
    const auto expectedPackage = expectedProfile == QLatin1String("personal") ? QStringLiteral("org.example.App.p_work") : QStringLiteral("org.example.App");
    if (!identity.isValid() || identity.storageId != storageId || identity.profileId != expectedProfile || identity.packageName != expectedPackage) {
        qCritical() << "Incorrect native KService Android identity:" << identity.storageId << identity.packageName << identity.profileId;
        return 2;
    }
    if (KWorkSpace::resolveAndroidApplicationIdentity(QStringLiteral("org.example.Unmarked.desktop")).isValid()
        || KWorkSpace::resolveAndroidApplicationIdentity(QStringLiteral("org.example.Conflicting.desktop")).isValid()) {
        qCritical() << "Unmarked or conflicting provider resolved as ATL";
        return 3;
    }
    // A stale menu token must never dispatch to the other profile with the same storage ID.
    const KWorkSpace::AndroidApplicationIdentity other{storageId,
        expectedProfile == QLatin1String("personal") ? QStringLiteral("org.example.App") : QStringLiteral("org.example.App.p_work"),
        expectedProfile == QLatin1String("personal") ? QStringLiteral("work") : QStringLiteral("personal")};
    if (KWorkSpace::canOpenAndroidApplicationInfo(other) || KWorkSpace::openAndroidApplicationInfo(other)) {
        qCritical() << "Stale colliding identity dispatched";
        return 4;
    }
    const bool available = KWorkSpace::canOpenAndroidApplicationInfo(identity);
    if (available != (mode != QLatin1String("absent"))) {
        qCritical() << "Installed native capability mismatch" << available << mode;
        return 5;
    }
    if (mode == QLatin1String("absent") && KWorkSpace::openAndroidApplicationInfo(identity)) {
        return 6;
    }
    if (mode == QLatin1String("open") && !KWorkSpace::openAndroidApplicationInfo(identity)) {
        return 7;
    }
    qInfo() << "Native shared ATL target verified" << identity.profileId << identity.packageName << mode;
    return 0;
}
