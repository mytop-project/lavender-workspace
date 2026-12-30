/*
    SPDX-FileCopyrightText: 2026 Onii Mediaworks

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

#include "applicationmanagement.h"
#include "androidapplicationmanagement_p.h"
#include "flatpakmanagement_p.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QGlobalStatic>
#include <QLibraryInfo>
#include <QProcess>
#include <QStandardPaths>
#include <QUrl>

#include <KApplicationTrader>
#include <KIO/ApplicationLauncherJob>
#include <KNotificationJobUiDelegate>
#include <KPluginMetaData>
#include <KService>

#ifdef HAVE_APPSTREAMQT
#include <AppStreamQt/pool.h>
#endif

namespace KWorkSpace
{
namespace
{
#ifdef HAVE_APPSTREAMQT
Q_GLOBAL_STATIC(AppStream::Pool, appstreamPool)
#endif

constexpr QLatin1String appstreamScheme("x-scheme-handler/appstream");

// The exact application for a storage ID. Never an alias, a desktop entry name or a display label.
KService::Ptr exactApplication(const QString &storageId)
{
    if (storageId.isEmpty()) {
        return {};
    }
    const auto service = KService::serviceByStorageId(storageId);
    return service && service->isApplication() && service->storageId() == storageId ? service : KService::Ptr{};
}

QStringList appStreamComponentIds(const KService::Ptr &service)
{
    QStringList ids;
#ifdef HAVE_APPSTREAMQT
    if (!appstreamPool.exists()) {
        appstreamPool->load();
    }
    const auto components =
        appstreamPool->componentsByLaunchable(AppStream::Launchable::KindDesktopId, service->desktopEntryName() + QLatin1String(".desktop")).toList();
    for (const auto &component : components) {
        ids.append(component.id());
    }
#else
    Q_UNUSED(service)
#endif
    return ids;
}

ApplicationIdentity resolve(const QString &storageId)
{
    ApplicationIdentity identity;
    const auto service = exactApplication(storageId);
    if (!service) {
        return identity;
    }
    identity.storageId = storageId;

    const auto flatpakId = service->property<QString>(QStringLiteral("X-Flatpak"));
    if (!flatpakId.isEmpty()) {
        // A Flatpak launcher is managed only as one exact deployment in one installation. The generic
        // AppStream route names a component, not a deployment, so there is no fallback to it.
        const auto entry = service->entryPath();
        const auto path = QDir::isAbsolutePath(entry) ? entry : QStandardPaths::locate(QStandardPaths::ApplicationsLocation, entry);
        const auto deployment = FlatpakManagement::installedDeployment(path, flatpakId);
        if (!deployment.isValid()) {
            return {};
        }
        identity.provider = ApplicationProviderKind::Flatpak;
        identity.flatpakRef = deployment.ref;
        identity.flatpakInstallation = deployment.installation;
        identity.flatpakDeploymentPath = deployment.deploymentPath;
        return identity;
    }

    const auto url = FlatpakManagement::appstreamUrl(appStreamComponentIds(service));
    if (url.isEmpty()) {
        return {};
    }
    identity.provider = ApplicationProviderKind::AppStream;
    identity.appStreamId = url.path();
    return identity;
}

QByteArray probeApplication(const QString &executable, const QStringList &arguments)
{
    if (executable.isEmpty()) {
        return {};
    }
    QProcess process;
    process.start(executable, arguments);
    if (!process.waitForStarted(100) || !process.waitForFinished(1200)) {
        if (process.state() != QProcess::NotRunning) {
            process.kill();
            process.waitForFinished(100);
        }
        return {};
    }
    return process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0 ? process.readAllStandardOutput() : QByteArray{};
}

struct AndroidAppsLauncher {
    QString executable;
    bool standalone = false;
};

AndroidAppsLauncher androidAppsLauncher()
{
    // Prefer the private Lavender Settings module only when the installed module actually
    // advertises the exact profile link and the installed Settings can discover it.
    const auto root = QLibraryInfo::path(QLibraryInfo::LibrariesPath);
    const QString pluginPath = root + QStringLiteral("/lavender-settings/plugins/plasma/kcms/systemsettings/kcm_rainbow_android_apps.so");
    const KPluginMetaData plugin(pluginPath);
    if (plugin.isValid() && plugin.pluginId() == QLatin1String("kcm_rainbow_android_apps")
        && AndroidApplicationManagement::advertisesAppLink(plugin.rawData())) {
        const auto settings = QStandardPaths::findExecutable(QStringLiteral("lavender-settings"));
        if (AndroidApplicationManagement::listsAndroidAppsModule(probeApplication(settings, {QStringLiteral("--list")}))) {
            return {settings, false};
        }
    }
    // Lilac and other native hosts use the same ATL views in the standalone application.
    // An older executable that only accepts a personal --app route is not a profile handler.
    const auto standalone = QStandardPaths::findExecutable(QStringLiteral("rainbow-android-apps"));
    if (AndroidApplicationManagement::advertisesStandaloneProfile(probeApplication(standalone, {QStringLiteral("--help")}))) {
        return {standalone, true};
    }
    return {};
}

QString permissionsLauncher()
{
    if (!KPluginMetaData::findPluginById(QStringLiteral("plasma/kcms/systemsettings"), QStringLiteral("kcm_app-permissions")).isValid()) {
        return {};
    }
    const auto lavender = QStandardPaths::findExecutable(QStringLiteral("lavender-settings-launch"));
    return lavender.isEmpty() ? QStandardPaths::findExecutable(QStringLiteral("kcmshell6")) : lavender;
}

// The URL the native handler receives for an already re-resolved identity.
QUrl managementUrl(const ApplicationIdentity &identity, const KService::Ptr &handler)
{
    if (!handler) {
        return {};
    }
    switch (identity.provider) {
    case ApplicationProviderKind::Flatpak:
        // Discover understands installed Flatpak refs even when AppStream metadata is missing.
        if (handler->storageId() == QLatin1String("org.kde.discover.urlhandler.desktop")) {
            for (const auto &path : QCoreApplication::libraryPaths()) {
                if (QFileInfo(path + QStringLiteral("/discover/flatpak-backend.so")).isFile()) {
                    return FlatpakManagement::flatpakUrl(identity.flatpakRef);
                }
            }
        }
        return {};
    case ApplicationProviderKind::AppStream:
        return FlatpakManagement::appstreamUrl({identity.appStreamId});
    case ApplicationProviderKind::None:
        break;
    }
    return {};
}
}

AndroidApplicationIdentity resolveAndroidApplicationIdentity(const QString &storageId)
{
    const auto service = exactApplication(storageId);
    if (!service || !service->property<QString>(QStringLiteral("X-Flatpak")).isEmpty()) {
        return {};
    }
    return AndroidApplicationManagement::resolveDesktop(storageId,
        service->property<bool>(QStringLiteral("X-Rainbow-Android-App")),
        service->property<QString>(QStringLiteral("X-Rainbow-Android-Profile")),
        service->property<QString>(QStringLiteral("StartupWMClass")));
}

bool canOpenAndroidApplicationInfo(const AndroidApplicationIdentity &identity)
{
    return identity.isValid() && resolveAndroidApplicationIdentity(identity.storageId) == identity && !androidAppsLauncher().executable.isEmpty();
}

bool openAndroidApplicationInfo(const AndroidApplicationIdentity &identity)
{
    if (!identity.isValid() || resolveAndroidApplicationIdentity(identity.storageId) != identity) {
        return false;
    }
    const auto launcher = androidAppsLauncher();
    const auto arguments = launcher.standalone ? AndroidApplicationManagement::standaloneAppInfoArguments(identity)
                                               : AndroidApplicationManagement::appInfoArguments(identity);
    return !arguments.isEmpty() && !launcher.executable.isEmpty() && QProcess::startDetached(launcher.executable, arguments);
}

ApplicationIdentity resolveApplicationIdentity(const QString &storageId)
{
    return resolve(storageId);
}

ApplicationManagementCapabilities capabilities(const ApplicationIdentity &identity)
{
    ApplicationManagementCapabilities result;
    if (!identity.isValid() || resolve(identity.storageId) != identity) {
        return result;
    }
    const auto handler = KApplicationTrader::preferredService(appstreamScheme);
    if (!managementUrl(identity, handler).isEmpty()) {
        result.canViewInSoftwareManager = true;
        result.softwareManagerIcon = handler->icon();
    }
    result.canManagePermissions = identity.provider == ApplicationProviderKind::Flatpak && !permissionsLauncher().isEmpty();
    return result;
}

bool open(const ApplicationIdentity &identity, ApplicationManagementAction action)
{
    if (!identity.isValid() || resolve(identity.storageId) != identity) {
        return false;
    }
    switch (action) {
    case ApplicationManagementAction::ManagePermissions: {
        const auto launcher = permissionsLauncher();
        return identity.provider == ApplicationProviderKind::Flatpak && !launcher.isEmpty()
            && QProcess::startDetached(launcher, FlatpakManagement::permissionArguments(identity.flatpakRef));
    }
    case ApplicationManagementAction::ViewInSoftwareManager: {
        const auto handler = KApplicationTrader::preferredService(appstreamScheme);
        const auto url = managementUrl(identity, handler);
        if (url.isEmpty()) {
            return false;
        }
        auto *job = new KIO::ApplicationLauncherJob(handler);
        job->setUrls({url});
        job->setUiDelegate(new KNotificationJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled));
        return job->exec();
    }
    }
    return false;
}
}
