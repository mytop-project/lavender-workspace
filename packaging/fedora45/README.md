# Fedora 45 Plasma preview

The workflows use pinned packaging inputs:
[Plasma Workspace](https://github.com/mytop-project/plasma-workspace/tree/75f852a300b88609e86005509f491e58c761eef0/packaging/fedora45)
and [Plasma Mobile](https://github.com/mytop-project/plasma-mobile/tree/500e70e35bdf65600d8dd213cdb4e5977db83998/packaging/fedora45).
Those revisions include the original Fedora source RPM checksums and patch provenance.

## Unstable preview repository

The Fedora Plasma preview workflow builds only on `unstable` and uses the
two exact packaging revisions pinned in the workflow. It verifies both
source RPM checksums, builds Workspace first, installs its matching
development packages for Mobile, and checks that the resulting package
set installs in the Fedora 45 x86_64 build container. The repository
artifact includes its packaging revisions.

GitHub Pages on this Workspace fork publishes the preview separately
from the Mytop compositor's native desktop repository. This workflow
requires Pages configured to deploy through Actions on this fork. The
provided `mytop-plasma-preview.repo` is disabled by default. Plasma RPMs
overlay Fedora's package names and are intended to be installed together
when opting into the preview. The existing LXQt session remains the
native desktop default. The Fedora container installation check does
not exercise session startup or Bazzite's deployment transaction.
