// SPDX-License-Identifier: GPL-2.0-or-later
#include "../flatpakmanagement.h"
#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTest>
#include <QProcess>

using namespace Kicker::FlatpakManagement;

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
        const QString deployment = root.path() + QLatin1Char('/') + ref + QLatin1Char('/') + QString(64, QLatin1Char('a'))
            + QStringLiteral("/export/share/applications/");
        const QString exports = root.path() + QStringLiteral("/exports/share/applications/");
        QVERIFY(QDir().mkpath(deployment));
        QVERIFY(QDir().mkpath(exports));
        const auto file = deployment + id + QStringLiteral(".desktop");
        QFile desktop(file);
        QVERIFY(desktop.open(QIODevice::WriteOnly));
        desktop.close();
        const auto entry = exports + id + QStringLiteral(".desktop");
        QVERIFY(QFile::link(file, entry));
        QCOMPARE(exportedRef(entry, id), ref);
        QCOMPARE(exportedRef(file, id), ref);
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
        QVERIFY(!uniquelyInstalled(ref, row + "org.example.LavenderFixture/x86_64/stable\tsystem\n"));
        QVERIFY(!uniquelyInstalled(ref, "org.example.LavenderFixture/x86_64/beta\tuser\n"));
        QVERIFY(!uniquelyInstalled(ref, "org.example.LavenderFixture/x86_64/stable\n"));
        QVERIFY(!uniquelyInstalled(ref, "org.example.lavenderfixture/x86_64/stable\tuser\n"));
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
    void actualInstalledExport()
    {
        const auto entry = qEnvironmentVariable("LAVENDER_TEST_FLATPAK_EXPORT");
        if (entry.isEmpty()) {
            QSKIP("Native installed Flatpak fixture not supplied.");
        }
        const QString id = QStringLiteral("org.example.LavenderFixture");
        if (qEnvironmentVariableIsSet("LAVENDER_TEST_AMBIGUOUS")) {
            QVERIFY(installedRef(entry, id).isEmpty());
        } else {
            QCOMPARE(installedRef(entry, id), QStringLiteral("app/org.example.LavenderFixture/x86_64/stable"));
        }
    }
};

QTEST_GUILESS_MAIN(TestFlatpakManagement)
#include "testflatpakmanagement.moc"
