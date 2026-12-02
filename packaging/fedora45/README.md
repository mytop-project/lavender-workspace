# Fedora 45 Plasma preview

The [Fedora preview workflow](../../.github/workflows/fedora-plasma-preview.yml)
pins
[Plasma Workspace](https://github.com/mytop-project/plasma-workspace/tree/3bc3dddab6b620cdfc59a47bd1230ca61e8845b8/packaging/fedora45)
and [Plasma Mobile](https://github.com/mytop-project/plasma-mobile/tree/2b95d1a93ee9e6891e5803d7ec3c3fca8d70772e/packaging/fedora45).
These Fedora 6.8.1 overlays include the source RPM checksums, patch
provenance and the per-display task fixes. Workspace also includes the separate
Mytop desktop layout, with a taskbar on each display detected at first login.

## Unstable preview repository

The Fedora Plasma preview workflow builds only on `unstable` and uses the
two exact packaging revisions pinned in the workflow. It verifies both
source RPM checksums, builds Workspace first, installs its matching
development packages for Mobile, and checks that the resulting package
set installs in the Fedora 45 x86_64 build container. The repository
artifact includes its packaging revisions.

The Mytop compositor's native desktop repository supplies
`mytop-plasma-session`, which adds the Plasma login entry. The separate
Plasma preview repository supplies the patched Workspace RPMs that provide
the separate desktop layout, per-display tasks and workspace widgets, plus
optional Mobile RPMs. The Mytop login detects the Workspace package marker
and enables the adapters when the compositor supports the private shell
connection. Set `MYTOP_PLASMA_ADAPTERS=0` to opt out or `1` for an older
patched Workspace package without the marker.

Publication requires GitHub Pages configured to deploy through Actions on
this Workspace fork. The provided `mytop-plasma-preview.repo` is disabled
by default. Plasma RPMs overlay Fedora's package names. Use the matching
Workspace and Mobile packages when opting into the mobile preview. The
existing LXQt session remains the native desktop default. The Fedora
container installation check does not exercise session startup or
Bazzite's deployment transaction.

## Workspace overlay patch set (6.8.1-3 base)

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
