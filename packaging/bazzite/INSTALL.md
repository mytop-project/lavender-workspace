# Installing Lavender on Bazzite

Status: written Dec 11 2026 from the packaging files only. **Nothing here has
been run on a Bazzite machine yet.** The first install is the test; record what
differs in this file.

Bazzite is an image-based Fedora (rpm-ostree). Its system files are read-only,
so Lavender is *layered*: rpm-ostree builds a new system deployment with the
Lavender packages added and boots into it on the next restart. The previous
deployment stays, so going back is one command or one choice in the boot menu.

Lavender installs beside stock Plasma (`../fedora45/README.md`): everything
lives under `/usr/lib/lavender`, no stock file changes, and the stock Plasma
session stays in the login menu.

## 1. Check that this machine matches

```
rpm-ostree status
grep -E '^(NAME|VERSION_ID)=' /etc/os-release
rpm -q plasma-workspace plasma-desktop libplasma
```

Lavender's packages are built for **Fedora 45** with Plasma **6.8.3** or
**6.8.4**, and they require the stock packages at exactly that version
(release suffix doesn't matter). Go on only if:

- `VERSION_ID=45`,
- the image is a KDE variant (plasma-workspace is installed), and
- `plasma-workspace`, `plasma-desktop` and `libplasma` all show the same
  version, 6.8.3 or 6.8.4. Note which one: it picks the build below.

If `rpm-ostree status` shows a pending deployment, restart into it first, or
the layer goes on top of an update you haven't booted.

## 2. Get the packages

Two sources, both unsigned for now (`gpgcheck=0`):

- **Lavender workspace** (this repo): the shell, task manager, kicker and
  screen saver bridge. Download the Actions artifact
  `lavender-fedora-45-x86_64-workspace-<version>` from the newest green
  "Fedora Lavender workspace RPMs" run, with `<version>` from step 1:

  ```
  mkdir -p ~/lavender-rpms && cd ~/lavender-rpms
  gh run download <run-id> -R mytop-project/lavender-workspace \
    -n lavender-fedora-45-x86_64-workspace-<version>
  ```

  Or download the zip from the run's page in a browser and unpack it into
  `~/lavender-rpms`. Use the `.rpm` files, not the `.src.rpm`.

- **Carabiner** (`mytop-project/carabiner`): the compositor
  (`mytop-compositor`) and the session entry, environment and launchers
  (`lavender-session`). They come from the Mytop Unstable repository, which
  Carabiner's `packaging/mytop-unstable.repo` describes. Copy that file to
  `/etc/yum.repos.d/mytop-unstable.repo` and change `enabled=0` to
  `enabled=1`, because rpm-ostree only reads enabled repositories.

## 3. Layer them

One transaction, so it either all goes in or nothing does:

```
cd ~/lavender-rpms
rpm-ostree install ./lavender-*.rpm mytop-compositor lavender-session
```

rpm-ostree prints the packages it adds. If it asks for anything that would
replace a stock package, stop: Lavender is built never to do that.

Before restarting, back up `~/.gtkrc-2.0` if it exists. In a Lavender session
the KDE GTK settings module still writes that file in your real home
(lavender-wiring-findings S2, open).

```
cp -a ~/.gtkrc-2.0 ~/.gtkrc-2.0.before-lavender 2>/dev/null
systemctl reboot
```

## 4. Log in

At the login screen, open the session menu and pick the Lavender session. The
stock Plasma session is still there. Lavender keeps its own settings under its
own config root, so stock Plasma's layout is not touched.

Known gaps at this stage (kwin-dependency-audit.md): KScreen shows no outputs
(the monitor layout comes from Carabiner's `output-layout` file), and global
shortcuts registered by apps don't work. Carabiner's own keys do.

## 5. Go back

Any of these returns to the system as it was before step 3:

- Pick the stock Plasma session at login. Lavender stays installed but unused.
- `rpm-ostree rollback`, then `systemctl reboot`: boots the deployment from
  before the layer.
- Pick the previous deployment in the boot menu.
- `rpm-ostree uninstall mytop-compositor lavender-session lavender-workspace lavender-shell lavender-libkworkspace lavender-libtaskmanager lavender-kicker-plugin lavender-screensaver-bridge`,
  then restart.

## 6. When Bazzite updates

Bazzite updates the base image on its own. The layered Lavender packages
require the exact Plasma version, so when the base moves to a new Plasma or
Fedora release, rpm-ostree can't fit them into the new deployment and the
update stops until they match. Either install the Lavender build for the new
version, or uninstall Lavender (step 5), update, and layer again.
