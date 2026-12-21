# Rainbow workspace libraries: API spec

Checked-in spec for the two shared libraries built here and used by Lavender, Lilac and the Rainbow
forks of KDE applets. Anything that uses them compares against this file before changing either side.
Tracker #1013 records why they exist and how they are named.

Source: KDE Plasma Workspace (`libkworkspace/`, `libtaskmanager/`, `components/sessionsprivate/`,
`applets/kicker/`) at the Plasma release in `build-lavender-rpms.sh`, plus
`lavender-workspace-mytop.patch` (behaviour) and `lavender-workspace-rainbow-names.patch` (names).
The API is KDE's API of that release, under the names below; the Mytop patch adds no public API.

## Compatibility rule
- Soname major `1` for both libraries. Any change that breaks the C++ ABI of an installed header,
  or removes or changes a QML type or property, bumps the soname and this file in the same commit.
- A Plasma release update that changes KDE's API of these files is such a change unless the
  diff of the installed headers is additive only.
- Users get the names through the CMake packages (they carry the compile definitions), never by
  hand-writing `Rainbow...` names in their sources: sources keep KDE's spellings.

## librainbow-workspace.so.1 (from KDE's libkworkspace6)
- Package: `lavender-libkworkspace` (library, QML), `lavender-workspace-devel` (headers, CMake).
- CMake: `find_package(RainbowWorkspace 1)`, target `Rainbow::Workspace`.
- Headers: `include/rainbow-workspace/`: `kdisplaymanager.h`, `kworkspace.h`, `sessionmanagement.h`,
  `autostartscriptdesktopfile.h`, `outputorderwatcher.h`, `config-libkworkspace.h`, `kworkspace_export.h`.
- Exported C++ names (source spelling = binary name), applied by the target's interface compile definitions:

  | Source | Binary |
  |---|---|
  | `SessionManagement` | `RainbowSessionManagement` |
  | `SessionBackend`, `LogindSessionBackend`, `DummySessionBackend`, `TestSessionBackend` | same with `Rainbow` prefix |
  | `KDisplayManager`, `SessEnt` | `RainbowDisplayManager`, `RainbowSessEnt` |
  | `namespace KWorkSpace` | `namespace RainbowWorkSpace` |
  | `OutputOrderWatcher` | `RainbowOutputOrderWatcher` |
  | `AutostartScriptDesktopFile` | `RainbowAutostartScriptDesktopFile` |

- QML module `com.oniimediaworks.rainbow.workspace` 1.0: `SessionManagement`.
- QML module `com.oniimediaworks.rainbow.sessions` 2.0 (KDE's `org.kde.plasma.private.sessions`):
  `SessionsModel`, `SessionManagement` (foreign).
- Mytop behaviour: `SessionManagement` uses Lavender's logout action when the Lavender session sets
  one (see the Mytop patch).

## librainbow-taskmanager.so.1 (from KDE's libtaskmanager)
- Package: `lavender-libtaskmanager` (library, QML), `lavender-workspace-devel` (headers, CMake).
- CMake: `find_package(RainbowTaskManager 1)`, target `Rainbow::TaskManager` (depends on `RainbowWorkspace`).
- Headers: `include/rainbow-taskmanager/`: `abstracttasksmodel.h`, `abstracttasksmodeliface.h`,
  `abstracttasksproxymodeliface.h`, `abstractwindowtasksmodel.h`, `activityinfo.h`,
  `concatenatetasksproxymodel.h`, `flattentaskgroupsproxymodel.h`, `launchertasksmodel.h`,
  `regionfiltermode.h`, `startuptasksmodel.h`, `taskfilterproxymodel.h`, `taskgroupingproxymodel.h`,
  `tasksmodel.h`, `tasktools.h`, `virtualdesktopinfo.h`, `waylandstartuptasksmodel.h`,
  `waylandtasksmodel.h`, `windowtasksmodel.h`, `taskmanager_export.h`.
- C++ namespace: source `TaskManager`, binary `RainbowTaskManager`. Exported classes: `AbstractTasksModel`,
  `AbstractTasksModelIface`, `AbstractTasksProxyModelIface`, `AbstractWindowTasksModel`, `ActivityInfo`,
  `ConcatenateTasksProxyModel`, `FlattenTaskGroupsProxyModel`, `LauncherTasksModel`, `StartupTasksModel`,
  `TaskFilterProxyModel`, `TaskGroupingProxyModel`, `TasksModel`, `VirtualDesktopInfo`,
  `WaylandStartupTasksModel`, `WaylandTasksModel`, `WindowTasksModel`; free functions in `tasktools.h`
  (`appDataFromUrl`, `windowUrlFromMetadata`, `servicesFromPid`, `servicesFromCmdLine`,
  `defaultApplication`, `launcherUrlsMatch`, `appsMatch`, `screenGeometry`, `runApp`).
- QML module `com.oniimediaworks.rainbow.taskmanager` 0.1 (KDE's `org.kde.taskmanager`):
  `AbstractTasksModel` (uncreatable), `ActivityInfo`, `RegionFilterMode`, `TasksModel`, `VirtualDesktopInfo`.
- Mytop behaviour: `WindowTasksModel` lists Carabiner's windows through the wlr foreign-toplevel
  protocol, and `VirtualDesktopInfo` follows ext-workspace (see the Mytop patch).

## QML-only modules built here
- `com.oniimediaworks.rainbow.kicker` 0.1 (KDE's `org.kde.plasma.private.kicker`), package
  `lavender-kicker-plugin`: the same types as KDE's, with Lavender's lock action in `SystemModel`.
- `com.oniimediaworks.rainbow.shell` (KDE's `org.kde.plasma.shell`): registered inside Lavender's
  `plasmashell`; only Lavender's shell package imports it.
