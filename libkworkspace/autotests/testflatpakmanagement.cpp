// SPDX-License-Identifier: GPL-2.0-or-later
#include "../flatpakmanagement_p.h"
#include <QDir>
#include <QFile>
#include <QProcess>
#include <QTemporaryDir>
#include <QTest>

// The public header is header-only for the value types, so no library link is needed here.
#include "../applicationmanagement.h"

using namespace KWorkSpace::FlatpakManagement;

class TestFlatpakManagement : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void desktopExport()
    {
        QTemporaryDir root;
        QVERIFY(root.isValid());
        const QString id = QStringLiteral("org.example.LavenderFixture");
        const QString ref = QStringLiteral("app/") + id + QStringLiteral("/x86_64/stable");
        const QString deployment = root.path() + QLatin1Char('/') + ref + QLatin1Char('/') + QString(64, QLatin1Char('a'));
        const QString exportDir = deployment + QStringLiteral("/export/share/applications/");
        const QString exports = root.path() + QStringLiteral("/exports/share/applications/");
        QVERIFY(QDir().mkpath(exportDir));
        QVERIFY(QDir().mkpath(exports));
        const auto file = exportDir + id + QStringLiteral(".desktop");
        QFile desktop(file);
        QVERIFY(desktop.open(QIODevice::WriteOnly));
        desktop.close();
        const auto entry = exports + id + QStringLiteral(".desktop");
        QVERIFY(QFile::link(file, entry));
        QCOMPARE(exportedRef(entry, id), ref);
        QCOMPARE(exportedRef(file, id), ref);
        // The deployment is the canonical commit directory, so a later update makes it stale.
        const auto exported = exportedDeployment(entry, id);
        QCOMPARE(exported.ref, ref);
        QCOMPARE(exported.deploymentPath, QFileInfo(deployment).canonicalFilePath());
        QVERIFY(exportedRef(entry, QStringLiteral("org.example.Wrong")).isEmpty());
        QVERIFY(QFile::copy(file, root.path() + QStringLiteral("/copy.desktop")));
        QVERIFY(exportedRef(root.path() + QStringLiteral("/copy.desktop"), id).isEmpty());
        QVERIFY(QFile::remove(entry));
        QVERIFY(exportedRef(file, id).isEmpty());
    }
    void inventory()
    {
        const QString ref = QStringLiteral("app/org.example.LavenderFixture/x86_64/stable");
        const QByteArray row = "org.example.LavenderFixture/x86_64/stable\tuser\n";
        QVERIFY(uniquelyInstalled(ref, row));
        QCOMPARE(uniqueInstallation(ref, row), QStringLiteral("user"));
        QCOMPARE(uniqueInstallation(ref, "app/org.example.LavenderFixture/x86_64/stable\textra-disk\n"), QStringLiteral("extra-disk"));
        QVERIFY(!uniquelyInstalled(ref, row + "org.example.LavenderFixture/x86_64/stable\tsystem\n"));
        QCOMPARE(installationsOf(ref, row + "org.example.LavenderFixture/x86_64/stable\tsystem\n"), QStringList({QStringLiteral("user"), QStringLiteral("system")}));
        QVERIFY(uniqueInstallation(ref, row + "org.example.LavenderFixture/x86_64/stable\tsystem\n").isEmpty());
        QVERIFY(!uniquelyInstalled(ref, "org.example.LavenderFixture/x86_64/beta\tuser\n"));
        QVERIFY(!uniquelyInstalled(ref, "org.example.LavenderFixture/x86_64/stable\n"));
        QVERIFY(!uniquelyInstalled(ref, "org.example.lavenderfixture/x86_64/stable\tuser\n"));
        // An installation name is never interpreted as an option.
        QVERIFY(!uniquelyInstalled(ref, "org.example.LavenderFixture/x86_64/stable\t--user\n"));
    }
    void infoArgumentsPerInstallation()
    {
        const QString ref = QStringLiteral("app/org.example.LavenderFixture/x86_64/stable");
        const QStringList tail{QStringLiteral("--arch=x86_64"), QStringLiteral("--"), QStringLiteral("org.example.LavenderFixture//stable")};
        auto expected = [&](const QString &option) {
            return QStringList{QStringLiteral("info"), QStringLiteral("--show-location"), option} + tail;
        };
        QCOMPARE(infoArguments(ref, QStringLiteral("user")), expected(QStringLiteral("--user")));
        QCOMPARE(infoArguments(ref, QStringLiteral("system")), expected(QStringLiteral("--system")));
        QCOMPARE(infoArguments(ref, QStringLiteral("extra-disk")), expected(QStringLiteral("--installation=extra-disk")));
        QVERIFY(infoArguments(ref, QStringLiteral("--user")).isEmpty());
        QVERIFY(infoArguments(ref, QString()).isEmpty());
        QVERIFY(infoArguments(QStringLiteral("app/org.example.Foo/x86_64/../bad"), QStringLiteral("user")).isEmpty());
    }
    void locationMustBeTheExportedDeployment()
    {
        QTemporaryDir root;
        QVERIFY(root.isValid());
        const QString current = root.path() + QStringLiteral("/current");
        const QString stale = root.path() + QStringLiteral("/stale");
        QVERIFY(QDir().mkpath(current));
        QVERIFY(QDir().mkpath(stale));
        const QString canonical = QFileInfo(current).canonicalFilePath();
        QVERIFY(locationMatches(current.toUtf8() + "\n", canonical));
        QVERIFY(locationMatches(current.toUtf8() + "/\n", canonical));
        // The native tool reports another deployment than the exported one: stale.
        QVERIFY(!locationMatches(stale.toUtf8() + "\n", canonical));
        QVERIFY(!locationMatches(QByteArray(), canonical));
        QVERIFY(!locationMatches("relative/path\n", canonical));
        QVERIFY(!locationMatches((root.path() + QStringLiteral("/gone")).toUtf8(), canonical));
        QVERIFY(!locationMatches(current.toUtf8(), QString()));
    }
    void managementUris()
    {
        const QString id = QStringLiteral("org.example.LavenderFixture");
        const QString ref = QStringLiteral("app/") + id + QStringLiteral("/x86_64/stable");
        QCOMPARE(appstreamUrl({id, id}).toString(), QStringLiteral("appstream:") + id);
        QCOMPARE(appstreamUrl({id}).path(), id);
        QVERIFY(appstreamUrl({id, QStringLiteral("org.example.Other")}).isEmpty());
        QVERIFY(appstreamUrl({QStringLiteral("invalid/id")}).isEmpty());
        QCOMPARE(flatpakUrl(ref).path(), ref);
        QCOMPARE(permissionArguments(ref), QStringList({QStringLiteral("kcm_app-permissions"), QStringLiteral("--args"), ref}));
        QVERIFY(permissionArguments(QStringLiteral("app/--foo/../stable")).isEmpty());
        QVERIFY(flatpakUrl(QStringLiteral("app/org.example.Foo/x86_64/../bad")).isEmpty());
    }
    void identityValues()
    {
        using namespace KWorkSpace;
        ApplicationIdentity none;
        QVERIFY(!none.isValid());

        ApplicationIdentity appstream;
        appstream.storageId = QStringLiteral("org.example.App.desktop");
        appstream.provider = ApplicationProviderKind::AppStream;
        QVERIFY(!appstream.isValid());
        appstream.appStreamId = QStringLiteral("org.example.App");
        QVERIFY(appstream.isValid());
        QCOMPARE(QVariant::fromValue(appstream).value<ApplicationIdentity>(), appstream);

        ApplicationIdentity flatpak;
        flatpak.storageId = QStringLiteral("org.example.App.desktop");
        flatpak.provider = ApplicationProviderKind::Flatpak;
        flatpak.flatpakRef = QStringLiteral("app/org.example.App/x86_64/stable");
        flatpak.flatpakInstallation = QStringLiteral("user");
        QVERIFY(!flatpak.isValid()); // no deployment
        flatpak.flatpakDeploymentPath = QStringLiteral("/d/1");
        QVERIFY(flatpak.isValid());

        // Any change of installation or deployment is a different identity.
        auto other = flatpak;
        QVERIFY(other == flatpak);
        other.flatpakInstallation = QStringLiteral("system");
        QVERIFY(other != flatpak);
        other = flatpak;
        other.flatpakDeploymentPath = QStringLiteral("/d/2");
        QVERIFY(other != flatpak);
        QVERIFY(flatpak != appstream);

        ApplicationManagementCapabilities caps;
        QVERIFY(!caps.can(ApplicationManagementAction::ViewInSoftwareManager));
        caps.canManagePermissions = true;
        QVERIFY(caps.can(ApplicationManagementAction::ManagePermissions));
        QVERIFY(!caps.can(ApplicationManagementAction::ViewInSoftwareManager));
    }
    void actualInstalledExport()
    {
        // Only a fixture supplied by the tester is inspected; no host Flatpak is probed otherwise.
        const auto entry = qEnvironmentVariable("LAVENDER_TEST_FLATPAK_EXPORT");
        if (entry.isEmpty()) {
            QSKIP("Native installed Flatpak fixture not supplied.");
        }
        const QString id = QStringLiteral("org.example.LavenderFixture");
        if (qEnvironmentVariableIsSet("LAVENDER_TEST_AMBIGUOUS")) {
            QVERIFY(installedRef(entry, id).isEmpty());
            QVERIFY(!installedDeployment(entry, id).isValid());
        } else {
            QCOMPARE(installedRef(entry, id), QStringLiteral("app/org.example.LavenderFixture/x86_64/stable"));
            const auto deployment = installedDeployment(entry, id);
            QVERIFY(deployment.isValid());
            QCOMPARE(deployment.deploymentPath, exportedDeployment(entry, id).deploymentPath);
        }
    }
};

QTEST_GUILESS_MAIN(TestFlatpakManagement)
#include "testflatpakmanagement.moc"
