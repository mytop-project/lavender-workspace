/*
    SPDX-FileCopyrightText: 2012 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2015 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2023 Harald Sitter <sitter@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "debug.h"
#include "shellcorona.h"
#include "softwarerendernotifier.h"
#ifdef WITH_KUSERFEEDBACKCORE
#include "userfeedback.h"
#endif

#include <QAction>
#include <QApplication>
#include <QCommandLineParser>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDebug>
#include <QDir>
#include <QLoggingCategory>
#include <QMessageBox>
#include <QPointer>
#include <QProcess>
#include <QPushButton>
#include <QQmlDebuggingEnabler>
#include <QQuickWindow>
#include <QSurfaceFormat>
#include <QVariant>

#include <KAboutData>
#include <KConfig>
#include <KCrash>
#include <KDBusService>
#include <KLocalizedString>
#include <KSignalHandler>

#include <csignal>

#if __has_include(<malloc.h>)
#include <malloc.h>
#include <unistd.h>
#endif

#if __has_include(<malloc.h>) && defined(__GLIBC__)
static void setupMalloc()
{
    // The default threshold is 128 * 1024, which can result in a large memory usage due to
    // fragmentation especially if we use the raster graphicssystem. On the other side if the
    // threshold is too low, free() starts to permanently ask the kernel about shrinking the heap.
    //
    // Setting M_TRIM_THRESHOLD also disables dynamic adjustment of M_MMAP_THRESHOLD, which is
    // important with wallpapers. The average amount of memory necessary to store a 4K wallpaper
    // is just under 32MB, the upper limit for M_MMAP_THRESHOLD. By disabling dynamic adjustment
    // of M_MMAP_THRESHOLD, we ensure that memory for wallpapers is allocated with direct mmaps
    // and released to the system individually without causing further fragmentation.
    const int pagesize = sysconf(_SC_PAGESIZE);
    mallopt(M_TRIM_THRESHOLD, 5 * pagesize);
}
#endif

int main(int argc, char *argv[])
{
#if __has_include(<malloc.h>) && defined(__GLIBC__)
    setupMalloc();
#endif

#if QT_CONFIG(qml_debug)
    if (qEnvironmentVariableIsSet("PLASMA_ENABLE_QML_DEBUG")) {
        QQmlDebuggingEnabler::enableDebugging(true);
    }
#endif

    auto format = QSurfaceFormat::defaultFormat();
    format.setOption(QSurfaceFormat::ResetNotification);
    QSurfaceFormat::setDefaultFormat(format);

    QCoreApplication::setAttribute(Qt::AA_DisableSessionManager);
    QCoreApplication::setAttribute(Qt::AA_ShareOpenGLContexts);

    QQuickWindow::setDefaultAlphaBuffer(true);

    // this works around a bug of Qt and the plasmashell protocol
    // consider disabling when layer-shell lands
    qputenv("QT_WAYLAND_DISABLE_FIXED_POSITIONS", {});
    // this variable controls whether to reconnect or exit if the compositor dies, given plasmashell does a lot of
    // bespoke wayland code disable for now. consider disabling when layer-shell lands
    qunsetenv("QT_WAYLAND_RECONNECT");
    const bool mytopSession = qEnvironmentVariable("XDG_SESSION_DESKTOP") == QLatin1String("mytop-native-lavender");
    // Lilac (the mobile shell) keeps its own config, separate from the desktop session's.
    const bool mytopMobile = mytopSession && qEnvironmentVariable("MYTOP_LAVENDER_SHELL_PLUGIN") == QLatin1String("org.kde.plasma.mobileshell");
    if (mytopSession) {
        KConfig::setMainConfigName(mytopMobile ? QStringLiteral("mytop-lilac-plasmashellrc") : QStringLiteral("mytop-env-plasmashellrc"));
    }
    // Qt documentation says:
    // https://doc.qt.io/qt-6/qquickgraphicsconfiguration.html#the-automatic-pipeline-cache
    //
    // The automatic pipeline cache uses a single file per application, but a
    // different one for each RHI backend (graphics API). This means that
    // changing to another graphics API in the next run of the application will
    // not lead to losing the pipeline cache generated in the previous run.
    // Applications with multiple QQuickWindow instances shown simultaneously may
    // however not benefit 100% since the automatic cache can only store the data
    // collected from one RHI object at a time. (and with the default threaded
    // render loop each window has its own RHI as rendering operates
    // independently on dedicated threads). To fully benefit from the disk
    // cache in application with multiple windows, prefer setting the filename
    // explicitly, per-window via setPipelineCacheSaveFile().
    //
    // The gains are minimal, disable until it's fixed.
    QCoreApplication::setAttribute(Qt::AA_DisableShaderDiskCache);

    QApplication app(argc, argv);

    qunsetenv("QT_WAYLAND_DISABLE_FIXED_POSITIONS");
    qputenv("QT_WAYLAND_RECONNECT", "1");

    // Quit on SIGTERM to properly save state. See systemd.kill(5).
    // https://bugs.kde.org/show_bug.cgi?id=470604
    KSignalHandler::self()->watchSignal(SIGTERM);
    QObject::connect(KSignalHandler::self(), &KSignalHandler::signalReceived, &app, [&app](int signal) {
        if (signal == SIGTERM) {
            app.quit();
        }
    });

    KLocalizedString::setApplicationDomain(QByteArrayLiteral("plasmashell"));

    // In this session Mytop supervises plasmashell and ends the desktop when it exits.
    // Only the shell process registers these actions, even when other apps inherit its environment.
    QAction quitMytopSession;
    QAction confirmMytopLogout;
    QPointer<QMessageBox> mytopLogoutPrompt;
    if (mytopSession) {
        app.setProperty("_mytop_session_logout", QVariant::fromValue<QObject *>(&quitMytopSession));
        app.setProperty("_mytop_session_confirm_logout", QVariant::fromValue<QObject *>(&confirmMytopLogout));
        QObject::connect(&quitMytopSession, &QAction::triggered, &app, &QCoreApplication::quit);
        QObject::connect(&confirmMytopLogout, &QAction::triggered, &app, [&app, &mytopLogoutPrompt] {
            if (mytopLogoutPrompt) {
                mytopLogoutPrompt->raise();
                mytopLogoutPrompt->activateWindow();
                return;
            }
            auto *prompt = new QMessageBox(QMessageBox::Question, i18n("Log Out"), i18n("End this Mytop desktop session?"), QMessageBox::Cancel);
            prompt->setAttribute(Qt::WA_DeleteOnClose);
            auto *logout = prompt->addButton(i18n("Log Out"), QMessageBox::AcceptRole);
            prompt->setDefaultButton(QMessageBox::Cancel);
            QObject::connect(logout, &QPushButton::clicked, &app, &QCoreApplication::quit);
            mytopLogoutPrompt = prompt;
            prompt->show();
        });
    }

    // The executable's path is added to the library/plugin paths.
    // This does not make much sense for plasmashell.
    app.removeLibraryPath(QCoreApplication::applicationDirPath());

    // Lavender's shell has its own identity (tracker #1036): program lavender-shell, D-Bus name
    // com.oniimediaworks.lavender-shell (KDBusService: reversed organization domain + application name),
    // global shortcut component lavender-shell. KDE's org.kde.plasmashell is kept as a short-term alias below.
    KAboutData aboutData(QStringLiteral("lavender-shell"), QString(), QStringLiteral(PROJECT_VERSION), i18n("Lavender Shell"), KAboutLicense::GPL);
    aboutData.setOrganizationDomain(QByteArrayLiteral("oniimediaworks.com"));

    KAboutData::setApplicationData(aboutData);
    KCrash::initialize();

    app.setQuitOnLastWindowClosed(false);

    bool replace = false;

    ShellCorona corona;
    {
        QCommandLineParser cliOptions;

        QCommandLineOption dbgOption(QStringList() << QStringLiteral("d") << QStringLiteral("qmljsdebugger"), i18n("Enable QML Javascript debugger"));

        QCommandLineOption noRespawnOption(QStringList() << QStringLiteral("n") << QStringLiteral("no-respawn"),
                                           i18n("Do not restart plasma-shell automatically after a crash"));

        QCommandLineOption shellPluginOption(QStringList() << QStringLiteral("p") << QStringLiteral("shell-plugin"),
                                             i18n("Force loading the given shell plugin"),
                                             QStringLiteral("plugin"),
                                             ShellCorona::defaultShell());

        QCommandLineOption replaceOption({QStringLiteral("replace")}, i18n("Replace an existing instance"));

#ifdef WITH_KUSERFEEDBACKCORE
        QCommandLineOption feedbackOption(QStringList() << QStringLiteral("feedback"), i18n("Lists the available options for user feedback"));
#endif
        cliOptions.addOption(dbgOption);
        cliOptions.addOption(noRespawnOption);
        cliOptions.addOption(shellPluginOption);
        cliOptions.addOption(replaceOption);
#ifdef WITH_KUSERFEEDBACKCORE
        cliOptions.addOption(feedbackOption);
#endif

        aboutData.setupCommandLine(&cliOptions);
        cliOptions.process(app);
        aboutData.processCommandLine(&cliOptions);

        // don't let the first KJob terminate us
        QCoreApplication::setQuitLockEnabled(false);

        corona.setShell(cliOptions.value(shellPluginOption));
        if (!corona.kPackage().isValid()) {
            qCritical() << "starting invalid corona" << corona.shell();
            return 1;
        }

#ifdef WITH_KUSERFEEDBACKCORE
        auto userFeedback = new UserFeedback(&corona, &corona);
        if (cliOptions.isSet(feedbackOption)) {
            QTextStream(stdout) << userFeedback->describeDataSources();
            return 0;
        }
#endif

        if (!cliOptions.isSet(noRespawnOption)) {
            KCrash::setFlags(KCrash::AutoRestart);
        }

        // Tells libnotificationmanager that we're the only true application that may own notification and job progress services
        qApp->setProperty("_plasma_dbus_master", true);

        QObject::connect(&corona, &ShellCorona::glInitializationFailed, &app, [&app, mytopSession]() {
            // scene graphs errors come from a thread
            // even though we process them in the main thread, app.exit could still process these events
            static bool s_multipleInvokations = false;
            if (s_multipleInvokations) {
                return;
            }
            s_multipleInvokations = true;

            qCritical("Open GL context could not be created");
            auto configGroup = KSharedConfig::openConfig()->group(QStringLiteral("QtQuickRendererSettings"));
            if (configGroup.readEntry("SceneGraphBackend") != QLatin1String("software")) {
                auto writeFlags = KConfigBase::WriteConfigFlags(KConfigBase::Persistent);
                if (!mytopSession) {
                    writeFlags |= KConfigBase::Global;
                }
                configGroup.writeEntry("SceneGraphBackend", "software", writeFlags);
                configGroup.sync();
                // Start this shell again, not whatever "plasmashell" is first on PATH (stock Plasma's).
                QProcess::startDetached(QCoreApplication::applicationFilePath(), app.arguments().mid(1));
            } else {
                QCoreApplication::setAttribute(Qt::AA_ForceRasterWidgets);
                QMessageBox::critical(nullptr,
                                      i18n("Plasma Failed To Start"),
                                      i18n("Plasma is unable to start as it could not correctly use OpenGL 2 or software fallback\nPlease check that your "
                                           "graphic drivers are set up correctly."));
            }
            app.exit(-1);
        });
        replace = cliOptions.isSet(replaceOption);
    }

    KDBusService service(KDBusService::Unique | KDBusService::StartupOption(replace ? KDBusService::Replace : 0));
    // Short-term compatibility alias (tracker #1036): stock KDE tools and callers not yet moved to
    // com.oniimediaworks.lavender-shell still reach this shell's objects through KDE's name. If another
    // shell already owns it, Lavender keeps running under its own name only.
    if (QDBusConnection::sessionBus().interface()->registerService(QStringLiteral("org.kde.plasmashell"),
                                                                   QDBusConnectionInterface::DontQueueService,
                                                                   QDBusConnectionInterface::DontAllowReplacement)
            .value()
        != QDBusConnectionInterface::ServiceRegistered) {
        qWarning() << "Lavender shell: org.kde.plasmashell is owned by another process; only com.oniimediaworks.lavender-shell is registered";
    }

    corona.init();
    SoftwareRendererNotifier::notifyIfRelevant();

    return app.exec();
}
