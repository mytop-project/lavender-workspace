# Fedora 45 Plasma preview

The [Fedora preview workflow](../../.github/workflows/fedora-plasma-preview.yml)
pins
[Plasma Workspace](https://github.com/mytop-project/plasma-workspace/tree/d2590488899b9992e55ea97b5c490104b45a1796/packaging/fedora45)
and [Plasma Mobile](https://github.com/mytop-project/plasma-mobile/tree/2b95d1a93ee9e6891e5803d7ec3c3fca8d70772e/packaging/fedora45).
These Fedora 6.8.1 overlays include the source RPM checksums, patch
provenance and the per-display task fixes.

## Unstable preview repository

The Fedora Plasma preview workflow builds only on `unstable` and uses the
two exact packaging revisions pinned in the workflow. It verifies both
source RPM checksums, builds Workspace first, installs its matching
development packages for Mobile, and checks that the resulting package
set installs in the Fedora 45 x86_64 build container. The repository
artifact includes its packaging revisions.

The Mytop compositor's native desktop repository supplies
`mytop-plasma-session`, which adds the Plasma login entry. The separate
Plasma preview repository supplies the patched Workspace and optional
Mobile RPMs required for Plasma's per-display tasks and workspace widgets.
Enable the adapters with `MYTOP_PLASMA_ADAPTERS=1` when launching the native
preview with those packages.

Publication requires GitHub Pages configured to deploy through Actions on
this Workspace fork. The provided `mytop-plasma-preview.repo` is disabled
by default. Plasma RPMs overlay Fedora's package names. Use the matching
Workspace and Mobile packages when opting into the mobile preview. The
existing LXQt session remains the native desktop default. The Fedora
container installation check does not exercise session startup or
Bazzite's deployment transaction.
