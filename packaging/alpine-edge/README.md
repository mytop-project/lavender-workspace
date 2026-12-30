# Rainbow workspace libraries for Alpine edge

Native `abuild` packaging of the shared Rainbow workspace libraries from the exact maintained
Lavender source commit. It installs beside stock Alpine Plasma and replaces nothing.

| Package | Contents (all under `/usr`) |
| --- | --- |
| `onii-rainbow-workspace` | `lib/librainbow-workspace.so.1*`, `lib/librainbow-taskmanager.so.1*`, QML `lib/qt6/qml/com/oniimediaworks/rainbow/{workspace,taskmanager,sessions}`, upstream licenses in `share/licenses/onii-rainbow-workspace` |
| `onii-rainbow-workspace-dev` | `lib/librainbow-*.so`, `include/rainbow-workspace`, `include/rainbow-taskmanager`, `lib/cmake/RainbowWorkspace`, `lib/cmake/RainbowTaskManager` |

The shell, panel, applets and every other plasma-workspace component are not built or packaged.
The C++, soname, CMake and QML names are the ones in `../fedora45/RAINBOW-LIBRARIES-API.md`.

## How it is built

- `ci-source.sh` resolves the selected source to one commit and runs `git archive` on it. The archive must list exactly the commit's tracked files, so no dirty file or build output enters. The commit's `PROJECT_VERSION` must equal the APKBUILD `pkgver`.
- `APKBUILD` configures the maintained top-level CMake, builds exactly `kworkspace kworkspaceplugin taskmanager taskmanagerplugin sessionsprivateplugin` (a missing target fails and lists similar names), and installs only the `libkworkspace`, `libtaskmanager` and `components/sessionsprivate` install scripts with `DESTDIR`. Any installed path outside the known library, QML, header and CMake paths fails the package step. No patches, no stock sources.
- `makedepends.txt` is the reviewed Alpine build dependency list and the only dependency input. An empty list stops the build.
- `ci-build.sh` runs in a fresh `alpine:edge` container, upgrades it, installs the list, generates a disposable `abuild` key, builds both `.apk` files and writes `build-receipt.txt`. `ci-check.sh` runs in a second fresh container. Nothing is cached and the private key stays in the container.

## Qualification (`ci-check.sh`)

It fails unless all of this holds, per architecture:

1. Stock edge matches `pins.env`: `plasma-workspace` 6.8.4-r0, `plasma-mobile` 6.8.4-r2, Qt 6.12.1, KF6 and ECM 6.32.0, and the source minimums (Qt 6.11, KF6 6.30) are met. The stock package names and build dependencies are reviewed from the pinned official aports commit; external APKBUILD code is not executed.
2. The stock workspace runtime, libraries, development headers and Plasma Mobile, installs first, then ours installs in a second native `apk add` transaction and removes nothing.
3. Exact package file lists, no file shared with a stock package, no shared package name or Provides, with the real Rainbow soname provides.
4. Real ELF `SONAME` values, no stock soname reused, no stock KDE library in `NEEDED`.
5. A tiny CMake project finds `RainbowWorkspace` and `RainbowTaskManager` under `/usr/lib/cmake`, links `Rainbow::Workspace`, references `RainbowWorkSpace::resolveApplicationIdentity` and runs it.
6. QML module directories carry `qmldir` and a plugin library.
7. `qualification-receipt.txt` records source SHA and version, package files and hashes, and the installed dependency list. It proves names, paths, linking and one call, not binary compatibility.

## Running it

Automatic source qualification on unstable, or manual `workflow_dispatch`: `.github/workflows/alpine-edge-rainbow-workspace.yml`, input `source` (commit SHA, branch or tag). It builds x86_64 on `ubuntu-24.04` and aarch64 on `ubuntu-24.04-arm`, uploads artifacts, and never publishes or releases.
