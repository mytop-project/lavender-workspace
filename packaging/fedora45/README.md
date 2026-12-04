# Lavender workspace, installed beside stock KDE Plasma

`lavender-workspace.spec` rebuilds the Fedora 45 Plasma Workspace sources
(6.8.3 and 6.8.4 source RPMs, checksums in `build-lavender-rpms.sh`) with the
Mytop source patch (`lavender-workspace-mytop.patch`) and ships only the
pieces the patch changes, each as its own package under `/usr/lib/lavender`.
The earlier overlay kept Fedora's package names and paths, so installing it
replaced stock Plasma. The repository name lives in `lavender-repo.conf` only.

## Pieces

| Package | Files under `/usr/lib/lavender` | Replaces, inside Lavender only |
| --- | --- | --- |
| `lavender-shell` | `bin/plasmashell`, `bin/lavender-adapters-v1`, QML `org.kde.plasma.shell` | `/usr/bin/plasmashell` |
| `lavender-libkworkspace` | `lib64/libkworkspace6.so.6*`, QML `org.kde.kworkspace` | stock `libkworkspace6` and its QML module |
| `lavender-libtaskmanager` | `lib64/libtaskmanager.so.6*`, QML `org.kde.taskmanager` | stock `libtaskmanager` and its QML module |
| `lavender-kicker-plugin` | QML `org.kde.plasma.private.kicker` | stock kicker QML plugin |
| `lavender-workspace` | none (requires the four above) | |

**Consumed from stock, not duplicated:** all other Plasma Workspace parts
(kded modules, krunner, startplasma, ksmserver, other applets, look-and-feel
and so on), libplasma, Plasma Desktop and its applets, KWin, KDE Frameworks,
Qt and the KDE applications. The package `Requires` the matching stock
packages at the same upstream version.

## Which path wins

The Lavender session puts `/usr/lib/lavender` first in `PATH`,
`LD_LIBRARY_PATH`, `QML_IMPORT_PATH`, `QML2_IMPORT_PATH`, `QT_PLUGIN_PATH`,
`XDG_DATA_DIRS` and `XDG_CONFIG_DIRS`. A path that exists under the prefix is
used; every other path falls through to stock. Swapping one more stock piece
for a Lavender fork therefore means adding one package that installs it at its
stock-relative path under the prefix. Removing the package returns to stock.
No stock file, package or configuration is touched, and nothing is registered
with `ldconfig`, no autostart entry, D-Bus service, systemd unit, polkit file,
icon, portal setting or session entry is installed here.

The build keeps `CMAKE_INSTALL_PREFIX=/usr`, so the shell keeps the stock
locations of every helper it launches; the files are then moved into the
prefix. The workflow fails if any file or `Provides` overlaps the stock
packages of the same release, if a package declares `Conflicts` or
`Obsoletes`, or if a file sits outside the prefix.

The pieces are built against the host's release. After the host moves to a new
release, install the Lavender build with the same release or remove Lavender
first (INSTALL.md in the Bazzite package folder).

## Upstream names that remain

These are interfaces consumed from stock KDE and stay compatible: the
`plasmashell` binary; `libkworkspace6.so.6`, `libtaskmanager.so.6`; QML
modules `org.kde.plasma.shell`, `org.kde.plasma.private.kicker`,
`org.kde.kworkspace`, `org.kde.taskmanager`; the `org.kde.plasmashell` and
`org.kde.PlasmaShell` D-Bus names; `org.kde.plasma.desktop` and
`org.kde.plasma.mobileshell` shell ids; the `plasma-` menu prefix and
`PLASMA_PLATFORM`. A later per-piece rename would touch them in the package
that owns them: `lavender-shell` (binary, shell QML, D-Bus names, shell ids),
`lavender-libkworkspace`, `lavender-libtaskmanager`, `lavender-kicker-plugin`
(their sonames and QML ids).
