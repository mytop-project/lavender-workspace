# Fedora 45 Plasma Workspace packaging

This patch set uses the Fedora 45
[Plasma Workspace 6.8.1-3 source RPM](https://kojipkgs.fedoraproject.org/packages/plasma-workspace/6.8.1/3.fc45/src/plasma-workspace-6.8.1-3.fc45.src.rpm).
Its SHA-256 is
`fd5558354458241d3497ce5fc2ae67807c5a19723c4b3c6d6f14f188110ab0c0`.

1. Verify the checksum and extract the RPM into a staging directory with
   `rpm2cpio plasma-workspace-6.8.1-3.fc45.src.rpm | cpio -id`.
2. Apply [the spec delta](plasma-workspace.spec.patch) in the staging
   directory with `patch --fuzz=0 -p1 < /path/to/plasma-workspace.spec.patch`.
3. Put [the Mytop source patch](plasma-workspace-6.8.1-mytop.patch) beside
   the original RPM sources. Keep the KDE archive, signature and Fedora
   patches from the source RPM. The spec applies the Mytop patch after
   Fedora's patches and builds both adapters using the Wayland protocols
   and [wlr-protocols-devel](https://packages.fedoraproject.org/pkgs/wlr-protocols/wlr-protocols-devel/fedora-45.html).

The spec retains the Fedora package names and uses release
`3.mytop.2.fc45`. Keep matching Workspace subpackages together because
Fedora pins some of their dependencies to the full release. Use the
[matching Plasma Mobile packaging](https://github.com/mytop-project/plasma-mobile/tree/packaging/fedora45/packaging/fedora45)
for the mobile shell. The specs preserve Fedora's KWin package dependencies.
The native Mytop session starts the Mytop compositor and Plasma Shell.
The Workspace RPM installs a versioned marker beside plasmashell when both
adapters are built, so the Mytop login can select the private connection.

The source patch carries commits `a27798d`, `a7c4f5e`, `977661e`,
`f5eb342`, `16260e9`, `31b265f` and `fc2e6c9` from the 6.6.7 port. The 6.8.1 adaptation keeps the newer
source's Wayland-only model selection and Qt-generated private protocol
code. It also backports the Plasma application menu's Lock action from
`deb7ef7`. The native action requires compositor commit `21a0267`, a
configured locker and the launcher's private Plasma adapters. Use
**Super+Escape** when the private Lock capability is unavailable. Stock
Plasma continues to use its screen-lock service.

New Mytop desktop profiles remember the number of screens they have
initialized. If another monitor appears later, the shell adds its default
taskbar without restoring panels removed from previously initialized screens.
The primary screen still owns the tray. Existing custom profiles keep their
current setup.

The source patch and spec delta reapplied with zero fuzz. Package builds
and runtime verification remain pending.
