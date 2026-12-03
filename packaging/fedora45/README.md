# Lavender Plasma Workspace, installed beside stock Plasma

`lavender-plasma-workspace.spec` repackages the Fedora 45 Plasma Workspace
sources (6.8.3 and 6.8.4 source RPMs, checksums in
`build-lavender-rpms.sh`) with the Mytop source patch
(`plasma-workspace-6.8.1-mytop.patch`). It replaces the earlier overlay of the
Fedora spec, which kept Fedora's package names and paths and therefore
replaced stock Plasma.

## What it builds

| Package | Contents (all under `/usr/lib/lavender`) |
| --- | --- |
| `lavender-plasma-workspace` | `bin/plasmashell`, `bin/plasmashell.mytop-adapters-v1`, QML `org.kde.plasma.private.kicker`, `org.kde.plasma.shell` |
| `lavender-plasma-workspace-libs` | `lib64/libkworkspace6.so.6*`, `lib64/libtaskmanager.so.6*`, QML `org.kde.kworkspace`, `org.kde.taskmanager` |

These are the only five pieces the Mytop patch changes (`shell/`,
`libkworkspace/`, `libtaskmanager/`, `applets/kicker/`). Everything else in
Plasma Workspace, plus libplasma, Plasma Desktop, KWin, KDE Frameworks and Qt,
is consumed from the host unchanged. The package `Requires` the stock
`plasma-workspace`, `plasma-desktop` and `libplasma` at exactly the same
upstream version.

The build keeps `CMAKE_INSTALL_PREFIX=/usr`, so the shell keeps the stock
locations of every helper it launches. The files are then moved into the
prefix. Nothing is registered with `ldconfig`, no autostart entry, D-Bus
service, systemd unit, polkit file, icon, portal setting or session entry is
installed, and the packages provide no soname or capability that stock Plasma
provides. The Lavender session finds the files through `PATH`,
`LD_LIBRARY_PATH` and `QML_IMPORT_PATH` (see the session scripts in
`desktop-linux`). The workflow check fails if any file or `Provides` overlaps
the stock packages of the same release, if a package declares `Conflicts` or
`Obsoletes`, or if a file sits outside the prefix.

Stock Plasma installs these upstream names elsewhere
(`/usr/bin/plasmashell`, `/usr/lib64/libkworkspace6.so.6`, ...). Do not
install the earlier `6.8.3-1.mytop.1` RPMs with the stock names beside these;
they replace stock Plasma.

The patched shell is built against the host's Plasma release. After the host
moves to a new Plasma release, install the Lavender build with the same
release, or remove Lavender first (INSTALL.md in the Bazzite package folder).
