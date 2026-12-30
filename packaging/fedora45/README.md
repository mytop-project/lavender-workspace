# Lavender workspace, installed beside stock KDE Plasma

`lavender-workspace.spec` builds the exact maintained Lavender source revision as an immutable Git archive. The source tree declares its Plasma baseline; Fedora 45 stock SRPMs provide build dependency metadata and stock overlap evidence only. Lavender ships its own shell and libraries under `/usr/lib/lavender`. No product source patches are applied during packaging.
The earlier overlay kept Fedora's package names and paths, so installing it
replaced stock Plasma. The repository name lives in `lavender-repo.conf` only.

## Pieces

| Package | Files under `/usr/lib/lavender` |
| --- | --- |
| `lavender-shell` | `bin/plasmashell`, `bin/lavender-adapters-v1`, QML `com.oniimediaworks.rainbow.shell`, applet `com.oniimediaworks.lavender.lock_logout` |
| `lavender-libkworkspace` | `lib64/librainbow-workspace.so.1*`, QML `com.oniimediaworks.rainbow.workspace` and `com.oniimediaworks.rainbow.sessions` |
| `lavender-libtaskmanager` | `lib64/librainbow-taskmanager.so.1*`, QML `com.oniimediaworks.rainbow.taskmanager` |
| `lavender-kicker-plugin` | QML `com.oniimediaworks.rainbow.kicker` |
| `lavender-workspace-devel` | headers and the `RainbowWorkspace` and `RainbowTaskManager` CMake packages |
| `lavender-workspace` | none (requires the pieces above) |

## Names: nothing shared with KDE (tracker #1013)

Rule (Mech, 2026-12-21): "Our libraries need to namespace differently, even if they're the same
code with only a single line changed." The libraries are shared by Lavender and Lilac, so they use
the shared environment name, `com.oniimediaworks.rainbow`.

The maintained source tree gives every forked piece
its own name (Lavender-only pieces, such as applets and the shell package, use `com.oniimediaworks.lavender`): sonames (`librainbow-workspace.so.1`, `librainbow-taskmanager.so.1`), CMake packages
(`RainbowWorkspace`, `RainbowTaskManager`, targets `Rainbow::Workspace`, `Rainbow::TaskManager`), C++
names (the `TaskManager` namespace becomes `RainbowTaskManager`; libkworkspace's exported classes get a
`Rainbow` prefix, passed as compile definitions like `QT_NAMESPACE`, so moc and every user of the
headers see the same names), QML module URIs, the shell's QML module and the lock/logout applet id.
QML type names stay KDE's, so forked QML only changes its imports.

KDE processes therefore never load a Lavender library, and a Lavender process that also loads KDE's
copy (a stock applet in Lavender's shell) has no duplicate symbols. CI proves it from the built
packages: no file, `Provides`, soname, QML module, CMake package, Plasma plugin or package id or
exported C++ symbol is shared with Fedora's Plasma packages (`check-kde-name-overlap.sh` from
carabiner), and Lavender's shell resolves the Rainbow libraries through RUNPATH alone.

Applets and the shell package from plasma-desktop that import these modules are forked in their own
repository under Rainbow ids, since a stock applet importing a KDE module gets KDE's module.

## How Lavender finds its files

Lavender's binaries and plugins find the Rainbow libraries through RUNPATH
(`/usr/lib/lavender/lib64`); no `LD_LIBRARY_PATH` is needed. The Lavender session adds the prefix to
the QML and plugin paths of its own processes only; with unique names these add files and replace
none. No stock file, package or configuration is touched.

The build keeps `CMAKE_INSTALL_PREFIX=/usr`, so the shell keeps the stock
locations of every helper it launches; the files are then moved into the
prefix. The workflow fails if any file or `Provides` overlaps the stock
packages of the same release, if a package declares `Conflicts` or
`Obsoletes`, or if a file sits outside the prefix.

The pieces are built against the host's release. After the host moves to a new
release, install the Lavender build with the same release or remove Lavender
first (INSTALL.md in the Bazzite package folder).

## Upstream names that remain

Interfaces consumed from stock KDE, not libraries: the `plasmashell` binary name (under the prefix,
started by absolute path) and the `org.kde.plasmashell` and `org.kde.PlasmaShell` D-Bus names. KDE and
Lavender logged in at the same time as the same user is not supported, the same as two Plasma
sessions (tracker #1013, section E).
