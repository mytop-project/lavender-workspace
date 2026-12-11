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

Both sets come from GitHub Actions artifacts for now, and both are unsigned.

- **Lavender workspace** (this repo): the shell, task manager, kicker and
  screen saver bridge. Artifact `lavender-fedora-45-x86_64-workspace-<version>`
  from the newest green "Fedora Lavender workspace RPMs" run, with `<version>`
  from step 1.
- **Carabiner** (`mytop-project/carabiner`): the compositor
  (`mytop-compositor`), the shared session launcher (`mytop-session-common`)
  and the Lavender login entry and launchers (`lavender-session`). Artifact
  `mytop-fedora-45-x86_64-unstable` from a "Fedora Unstable packages" run on
  `develop` or `unstable`. Carabiner builds `lavender-session` only in its
  Fedora 45 job, so a Fedora 44 artifact won't have it. The published Mytop Unstable repository
  (`packaging/mytop-unstable.repo`) was last built on Dec 1, before
  `lavender-session` was added, so it can't supply it until Carabiner's
  develop is promoted to unstable.

```
mkdir -p ~/lavender-rpms/all ~/lavender-rpms/use && cd ~/lavender-rpms/all
gh run download <workspace-run-id> -R mytop-project/lavender-workspace \
  -n lavender-fedora-45-x86_64-workspace-<version>
gh run download <carabiner-run-id> -R mytop-project/carabiner \
  -n mytop-fedora-45-x86_64-unstable
```

Or download both zips from the run pages in a browser and unpack them into
`~/lavender-rpms/all`. Then copy only these into `~/lavender-rpms/use`
(binary `.rpm` files, not `.src.rpm`):

- `lavender-workspace`, `lavender-shell`, `lavender-libkworkspace`,
  `lavender-libtaskmanager`, `lavender-kicker-plugin`,
  `lavender-screensaver-bridge`
- `mytop-compositor`, `mytop-session-common`, `lavender-session`

The other Carabiner packages (the LXQt session, container tools, OBS capture
draft) aren't needed for Lavender.

## 3. Layer them

One transaction, so it either all goes in or nothing does. rpm-ostree takes
the remaining dependencies (foot, swaylock, wlroots and so on) from the Fedora
repositories Bazzite already has:

```
cd ~/lavender-rpms/use
rpm-ostree install ./*.rpm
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
- `rpm-ostree uninstall mytop-compositor mytop-session-common lavender-session lavender-workspace lavender-shell lavender-libkworkspace lavender-libtaskmanager lavender-kicker-plugin lavender-screensaver-bridge`,
  then restart.

## 6. When Bazzite updates

Bazzite updates the base image on its own. The layered Lavender packages
require the exact Plasma version, so when the base moves to a new Plasma or
Fedora release, rpm-ostree can't fit them into the new deployment and the
update stops until they match. Either install the Lavender build for the new
version, or uninstall Lavender (step 5), update, and layer again.
