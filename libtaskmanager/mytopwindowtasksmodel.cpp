/*
    SPDX-FileCopyrightText: 2026 Mytop contributors
    SPDX-License-Identifier: LGPL-2.1-only OR LGPL-3.0-only OR LicenseRef-KDE-Accepted-LGPL
*/

#include "abstractwindowtasksmodel.h"
#include "tasktools.h"
#include "virtualdesktopinfo.h"

#include <qwayland-wlr-foreign-toplevel-management-unstable-v1.h>

#include <QDateTime>
#include <QGuiApplication>
#include <QScreen>
#include <QUuid>
#include <QWaylandClientExtension>
#include <qpa/qplatformnativeinterface.h>

#include <cstring>

namespace TaskManager
{
class MytopToplevel : public QObject, public QtWayland::zwlr_foreign_toplevel_handle_v1
{
    Q_OBJECT

public:
    MytopToplevel(::zwlr_foreign_toplevel_handle_v1 *handle, QObject *parent)
        : QObject(parent)
        , zwlr_foreign_toplevel_handle_v1(handle)
    {
    }

    ~MytopToplevel() override
    {
        if (object()) {
            destroy();
        }
    }

    struct Snapshot {
        QString title;
        QString appId;
        QList<wl_output *> outputs;
        bool active = false;
        bool minimized = false;
        bool maximized = false;
        bool fullScreen = false;

        bool operator==(const Snapshot &) const = default;
    };

    const QString id = QUuid::createUuid().toString();
    Snapshot current;
    AppData app;
    QDateTime lastActivated;
    bool ready = false;

Q_SIGNALS:
    void changed();
    void closed();

protected:
    void zwlr_foreign_toplevel_handle_v1_title(const QString &title) override
    {
        m_pending.title = title;
    }

    void zwlr_foreign_toplevel_handle_v1_app_id(const QString &appId) override
    {
        m_pending.appId = appId;
    }

    void zwlr_foreign_toplevel_handle_v1_output_enter(wl_output *output) override
    {
        if (!m_pending.outputs.contains(output)) {
            m_pending.outputs.append(output);
        }
    }

    void zwlr_foreign_toplevel_handle_v1_output_leave(wl_output *output) override
    {
        m_pending.outputs.removeAll(output);
    }

    void zwlr_foreign_toplevel_handle_v1_state(wl_array *states) override
    {
        m_pending.active = false;
        m_pending.minimized = false;
        m_pending.maximized = false;
        m_pending.fullScreen = false;
        const auto *bytes = static_cast<const char *>(states->data);
        for (size_t i = 0; i < states->size / sizeof(uint32_t); ++i) {
            uint32_t state;
            std::memcpy(&state, bytes + i * sizeof(state), sizeof(state));
            switch (state) {
            case state_activated:
                m_pending.active = true;
                break;
            case state_minimized:
                m_pending.minimized = true;
                break;
            case state_maximized:
                m_pending.maximized = true;
                break;
            case state_fullscreen:
                m_pending.fullScreen = true;
                break;
            }
        }
    }

    void zwlr_foreign_toplevel_handle_v1_done() override
    {
        if (ready && m_pending == current) {
            return;
        }
        if (m_pending.appId != current.appId) {
            app = appDataFromUrl(windowUrlFromMetadata(m_pending.appId, 0, {}));
        }
        if (m_pending.active && !current.active) {
            lastActivated = QDateTime::currentDateTime();
        }
        current = m_pending;
        ready = true;
        Q_EMIT changed();
    }

    void zwlr_foreign_toplevel_handle_v1_closed() override
    {
        destroy();
        Q_EMIT closed();
        deleteLater();
    }

private:
    Snapshot m_pending;
};

class MytopToplevelManager : public QWaylandClientExtensionTemplate<MytopToplevelManager>, public QtWayland::zwlr_foreign_toplevel_manager_v1
{
    Q_OBJECT

public:
    MytopToplevelManager()
        : QWaylandClientExtensionTemplate(2)
    {
        connect(this, &QWaylandClientExtension::activeChanged, this, [this] {
            if (isActive()) {
                m_manager = object();
            } else {
                Q_EMIT cleared();
                close();
            }
        });
    }

    ~MytopToplevelManager() override
    {
        close();
    }

Q_SIGNALS:
    void toplevelCreated(MytopToplevel *toplevel);
    void cleared();

protected:
    void zwlr_foreign_toplevel_manager_v1_toplevel(::zwlr_foreign_toplevel_handle_v1 *handle) override
    {
        Q_EMIT toplevelCreated(new MytopToplevel(handle, this));
    }

    void zwlr_foreign_toplevel_manager_v1_finished() override
    {
        ::zwlr_foreign_toplevel_manager_v1_destroy(object());
        m_manager = nullptr;
        Q_EMIT cleared();
        close();
    }

private:
    void close()
    {
        const auto toplevels = findChildren<MytopToplevel *>(Qt::FindDirectChildrenOnly);
        for (auto *toplevel : toplevels) {
            delete toplevel;
        }
        if (m_manager) {
            stop();
            ::zwlr_foreign_toplevel_manager_v1_destroy(m_manager);
            m_manager = nullptr;
        }
    }

    ::zwlr_foreign_toplevel_manager_v1 *m_manager = nullptr;
};

class MytopWindowTasksModel : public AbstractWindowTasksModel
{
public:
    MytopWindowTasksModel()
    {
        connect(&m_manager, &MytopToplevelManager::toplevelCreated, this, [this](MytopToplevel *window) {
            connect(window, &MytopToplevel::changed, this, [this, window] {
                const auto row = m_windows.indexOf(window);
                if (row < 0) {
                    const int next = m_windows.size();
                    beginInsertRows({}, next, next);
                    m_windows.append(window);
                    endInsertRows();
                } else {
                    const auto changed = index(row, 0);
                    Q_EMIT dataChanged(changed, changed);
                }
            });
            connect(window, &MytopToplevel::closed, this, [this, window] {
                const auto row = m_windows.indexOf(window);
                if (row >= 0) {
                    beginRemoveRows({}, row, row);
                    m_windows.removeAt(row);
                    endRemoveRows();
                }
            });
        });
        connect(&m_manager, &MytopToplevelManager::cleared, this, [this] {
            beginResetModel();
            m_windows.clear();
            endResetModel();
        });
        connect(&m_workspace, &VirtualDesktopInfo::currentDesktopChanged, this, [this] {
            if (!m_windows.isEmpty()) {
                Q_EMIT dataChanged(index(0, 0), index(m_windows.size() - 1, 0), {VirtualDesktops, IsOnAllVirtualDesktops});
            }
        });
        const auto refreshScreens = [this] {
            if (!m_windows.isEmpty()) {
                Q_EMIT dataChanged(index(0, 0), index(m_windows.size() - 1, 0), {ScreenGeometry});
            }
        };
        connect(qGuiApp, &QGuiApplication::screenAdded, this, refreshScreens);
        connect(qGuiApp, &QGuiApplication::screenRemoved, this, refreshScreens);
    }

    int rowCount(const QModelIndex &parent = {}) const override
    {
        return parent.isValid() ? 0 : m_windows.size();
    }

    QModelIndex index(int row, int column = 0, const QModelIndex &parent = {}) const override
    {
        return hasIndex(row, column, parent) ? createIndex(row, column, m_windows.at(row)) : QModelIndex();
    }

    QVariant data(const QModelIndex &index, int role) const override
    {
        const auto *window = windowAt(index);
        if (!window) {
            return {};
        }

        switch (role) {
        case Qt::DisplayRole:
            return window->current.title;
        case Qt::DecorationRole:
            return window->app.icon;
        case AppId:
            return window->app.id.isEmpty() ? window->current.appId : window->app.id;
        case AppName:
            return window->app.name.isEmpty() ? window->current.appId : window->app.name;
        case GenericName:
            return window->app.genericName;
        case LauncherUrl:
        case LauncherUrlWithoutIcon:
            return window->app.url;
        case WinIdList:
            return QVariantList{window->id};
        case IsWindow:
        case IsClosable:
        case IsMaximizable:
        case IsMinimizable:
            return true;
        case IsActive:
            return window->current.active;
        case IsMaximized:
            return window->current.maximized;
        case IsMinimized:
        case IsHidden:
            return window->current.minimized;
        case IsFullScreen:
            return window->current.fullScreen;
        case VirtualDesktops: {
            const auto currentWorkspace = m_workspace.currentDesktop();
            return currentWorkspace.isValid() ? QVariantList{currentWorkspace} : QVariantList{};
        }
        case IsOnAllVirtualDesktops:
            // Mytop advertises only the current workspace. Keep the list usable
            // without the workspace adapter, when there is no pager model.
            return !m_workspace.currentDesktop().isValid();
        case LastActivated:
            return window->lastActivated;
        case ScreenGeometry:
            return screenGeometryFor(*window);
        default:
            return AbstractWindowTasksModel::data(index, role);
        }
    }

    void requestActivate(const QModelIndex &index) override
    {
        auto *window = windowAt(index);
        if (window) {
            auto *application = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
            if (application) {
                if (auto *seat = application->seat()) {
                    window->activate(seat);
                }
            }
        }
    }

    void requestToggleMinimized(const QModelIndex &index) override
    {
        if (auto *window = windowAt(index)) {
            if (window->current.minimized) {
                window->unset_minimized();
            } else {
                window->set_minimized();
            }
        }
    }

    void requestToggleMaximized(const QModelIndex &index) override
    {
        if (auto *window = windowAt(index)) {
            if (window->current.maximized) {
                window->unset_maximized();
            } else {
                window->set_maximized();
            }
        }
    }

    void requestClose(const QModelIndex &index) override
    {
        if (auto *window = windowAt(index)) {
            window->close();
        }
    }

private:
    static QRect screenGeometryFor(const MytopToplevel &window)
    {
        auto *native = QGuiApplication::platformNativeInterface();
        if (!native) {
            return {};
        }
        const auto screens = QGuiApplication::screens();
        // Plasma's role holds one screen. Keep using the earliest matching
        // output while a floating window spans more than one display.
        for (auto *output : window.current.outputs) {
            for (auto *screen : screens) {
                if (native->nativeResourceForScreen("output", screen) == output) {
                    return screen->geometry();
                }
            }
        }
        return {};
    }

    MytopToplevel *windowAt(const QModelIndex &index) const
    {
        if (!index.isValid() || index.model() != this || index.column() != 0 || index.row() >= m_windows.size()) {
            return nullptr;
        }
        auto *window = m_windows.at(index.row());
        return index.internalPointer() == window && window->object() ? window : nullptr;
    }

    QList<MytopToplevel *> m_windows;
    VirtualDesktopInfo m_workspace;
    MytopToplevelManager m_manager;
};

Q_DECL_HIDDEN AbstractTasksModel *createMytopWindowTasksModel()
{
    return new MytopWindowTasksModel;
}
}

#include "mytopwindowtasksmodel.moc"
