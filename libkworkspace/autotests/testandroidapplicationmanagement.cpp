// SPDX-License-Identifier: LGPL-2.0-or-later
#include "../androidapplicationmanagement_p.h"
#include <QTest>

using namespace KWorkSpace;
using namespace KWorkSpace::AndroidApplicationManagement;

class TestAndroidApplicationManagement : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void exactDesktopIdentity()
    {
        const auto personal = resolveDesktop(QStringLiteral("org.example.App.desktop"), true, {}, QStringLiteral("org.example.App"));
        QVERIFY(personal.isValid());
        QCOMPARE(personal.packageName, QStringLiteral("org.example.App"));
        QCOMPARE(personal.profileId, QStringLiteral("personal"));
        QCOMPARE(QVariant::fromValue(personal).value<AndroidApplicationIdentity>(), personal);
        QCOMPARE(appInfoArguments(personal), QStringList({QStringLiteral("kcm_rainbow_android_apps"), QStringLiteral("--args"), QStringLiteral("personal org.example.App")}));
        const auto work = resolveDesktop(QStringLiteral("org.example.App.p_work_profile.desktop"), true, QStringLiteral("work-profile"), QStringLiteral("org.example.App.p_work_profile"));
        QVERIFY(work.isValid());
        QCOMPARE(work.packageName, personal.packageName);
        QCOMPARE(work.profileId, QStringLiteral("work-profile"));
        QCOMPARE(appInfoArguments(work).last(), QStringLiteral("work-profile org.example.App"));
        QCOMPARE(standaloneAppInfoArguments(work), QStringList({QStringLiteral("--profile"), QStringLiteral("work-profile"), QStringLiteral("--app"), QStringLiteral("org.example.App")}));
        QVERIFY(personal != work);
    }
    void identityCollisionsAndMalformedMetadata()
    {
        // A literal personal package with the same desktop ID as a work package is not the same target.
        const auto personal = resolveDesktop(QStringLiteral("org.example.App.p_work.desktop"), true, {}, QStringLiteral("org.example.App.p_work"));
        const auto work = resolveDesktop(personal.storageId, true, QStringLiteral("work"), QStringLiteral("org.example.App.p_work"));
        QVERIFY(personal.isValid());
        QVERIFY(work.isValid());
        QVERIFY(personal != work);
        QCOMPARE(personal.packageName, QStringLiteral("org.example.App.p_work"));
        QCOMPARE(work.packageName, QStringLiteral("org.example.App"));
        QVERIFY(!resolveDesktop(personal.storageId, true, QStringLiteral("other"), QStringLiteral("org.example.App.p_work")).isValid());
        QVERIFY(!resolveDesktop(personal.storageId, true, QStringLiteral("bad_profile"), QStringLiteral("org.example.App.p_work")).isValid());
        QVERIFY(!resolveDesktop(personal.storageId, true, {}, QStringLiteral("org.example.Other")).isValid());
        QVERIFY(!resolveDesktop(personal.storageId, false, {}, QStringLiteral("org.example.App.p_work")).isValid());
        QVERIFY(!resolveDesktop(QStringLiteral("../org.example.App.desktop"), true, {}, QStringLiteral("../org.example.App")).isValid());
        QVERIFY(appInfoArguments({work.storageId, QStringLiteral("org.example.Other"), work.profileId}).isEmpty());
        QVERIFY(appInfoArguments({work.storageId, work.packageName, QStringLiteral("personal")}).isEmpty());
        QVERIFY(standaloneAppInfoArguments({work.storageId, work.packageName, QStringLiteral("personal")}).isEmpty());
    }
    void actualCapabilityMetadataAndListing()
    {
        QVERIFY(!advertisesAppLink({}));
        QVERIFY(!advertisesAppLink({{QStringLiteral("X-Rainbow-Android-AppLink"), QStringLiteral("true")}}));
        QVERIFY(advertisesAppLink({{QStringLiteral("X-Rainbow-Android-AppLink"), true}}));
        QVERIFY(listsAndroidAppsModule("Available modules:\nkcm_rainbow_android_apps   - Android apps\n"));
        QVERIFY(!listsAndroidAppsModule("other_kcm_rainbow_android_apps - Android apps\nname - kcm_rainbow_android_apps\n"));
        QVERIFY(advertisesStandaloneProfile("  --profile <profile>   Select the Android profile for --app.\n"));
        QVERIFY(!advertisesStandaloneProfile("  --app <package>   Open an installed app.\n"));
        QVERIFY(!advertisesStandaloneProfile("  --other-profile <profile>   Wrong option.\n"));
    }
};
QTEST_GUILESS_MAIN(TestAndroidApplicationManagement)
#include "testandroidapplicationmanagement.moc"
