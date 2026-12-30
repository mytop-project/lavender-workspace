/*
    SPDX-FileCopyrightText: 2026 Onii Mediaworks

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

#pragma once

#include "kworkspace_export.h"

#include <QString>
#include <QMetaType>

namespace KWorkSpace
{
/**
 * The management actions a launcher can offer for an installed application.
 */
enum class ApplicationManagementAction {
    /** Open the application in the native software center (Discover). */
    ViewInSoftwareManager,
    /** Open the native application permissions module. Flatpak applications only. */
    ManagePermissions,
};

/**
 * What kind of installed-software record backs an application.
 */
enum class ApplicationProviderKind {
    /** No exact provider could be established. The identity is not valid. */
    None,
    /** An AppStream component that launches exactly this desktop file. */
    AppStream,
    /** One deployment of a Flatpak ref in one Flatpak installation. */
    Flatpak,
};

/**
 * The exact provider identity of one installed application.
 *
 * It is a value that can be stored and later handed back to capabilities() and open(),
 * which resolve it again and refuse it if anything changed in between.
 */
struct ApplicationIdentity {
    /** Exact KService storage ID, for example "org.kde.kate.desktop". Never an alias or a display label. */
    QString storageId;
    ApplicationProviderKind provider = ApplicationProviderKind::None;
    /** Exact AppStream component ID (AppStream providers only). */
    QString appStreamId;
    /** Flatpak ref "app/ID/ARCH/BRANCH" (Flatpak providers only). */
    QString flatpakRef;
    /** Flatpak installation: "user", "system" or the name of an additional installation (Flatpak providers only). */
    QString flatpakInstallation;
    /** Canonical path of the current deployment of the ref in that installation (Flatpak providers only). */
    QString flatpakDeploymentPath;

    bool isValid() const
    {
        switch (provider) {
        case ApplicationProviderKind::AppStream:
            return !storageId.isEmpty() && !appStreamId.isEmpty();
        case ApplicationProviderKind::Flatpak:
            return !storageId.isEmpty() && !flatpakRef.isEmpty() && !flatpakInstallation.isEmpty() && !flatpakDeploymentPath.isEmpty();
        case ApplicationProviderKind::None:
            break;
        }
        return false;
    }

    friend bool operator==(const ApplicationIdentity &, const ApplicationIdentity &) = default;
};

/**
 * Which management actions are currently possible for an identity.
 */
struct ApplicationManagementCapabilities {
    bool canViewInSoftwareManager = false;
    bool canManagePermissions = false;
    /** Icon name of the native handler that opens the software center, for presenting the action. */
    QString softwareManagerIcon;

    bool can(ApplicationManagementAction action) const
    {
        switch (action) {
        case ApplicationManagementAction::ViewInSoftwareManager:
            return canViewInSoftwareManager;
        case ApplicationManagementAction::ManagePermissions:
            return canManagePermissions;
        }
        return false;
    }
};

/**
 * Resolves the exact provider identity of the application whose KService storage ID is exactly @p storageId.
 *
 * Returns an identity with isValid() == false if the service does not exist, is not an application,
 * is only matched through an alias, or no exact provider can be established. A Flatpak application whose
 * ref, installation or current deployment is stale or ambiguous never falls back to a generic AppStream match.
 */
KWORKSPACE_EXPORT ApplicationIdentity resolveApplicationIdentity(const QString &storageId);

/**
 * Re-resolves @p identity and reports the actions available for it.
 * Everything is false if the application now resolves to a different identity or to none.
 */
KWORKSPACE_EXPORT ApplicationManagementCapabilities capabilities(const ApplicationIdentity &identity);

/**
 * Re-resolves @p identity, and if it is unchanged and the action is available, hands it to the native
 * Discover handler or application permissions module. Never uninstalls anything itself.
 * @return true if the native handler was started.
 */
KWORKSPACE_EXPORT bool open(const ApplicationIdentity &identity, ApplicationManagementAction action);

/** The exact Android package and profile of an ATL-generated launcher. Separate from the existing
 *  AppStream/Flatpak identity to preserve its ABI and avoid treating Android profiles as host installations. */
struct AndroidApplicationIdentity {
    QString storageId;
    QString packageName;
    QString profileId;

    bool isValid() const { return !storageId.isEmpty() && !packageName.isEmpty() && !profileId.isEmpty(); }
    friend bool operator==(const AndroidApplicationIdentity &, const AndroidApplicationIdentity &) = default;
};

/** Resolve a native ATL desktop record, never an alias, display name or generic AppStream match. */
KWORKSPACE_EXPORT AndroidApplicationIdentity resolveAndroidApplicationIdentity(const QString &storageId);

/** True only if the same Android identity and an installed profile-aware Settings handler are available. */
KWORKSPACE_EXPORT bool canOpenAndroidApplicationInfo(const AndroidApplicationIdentity &identity);

/** Hand the exact profile/package to the existing native Android Apps Settings page or profile-aware standalone manager. */
KWORKSPACE_EXPORT bool openAndroidApplicationInfo(const AndroidApplicationIdentity &identity);
}

Q_DECLARE_METATYPE(KWorkSpace::ApplicationIdentity)

Q_DECLARE_METATYPE(KWorkSpace::AndroidApplicationIdentity)
