# Installing Lavender on Bazzite: historical test instructions

**Archived, not an active installer.** This record describes the December 2026
unsigned, temporary test repository. Do not download or layer those historical
packages. Current Lavender libraries and package names are defined by the
[side-by-side Fedora packaging](../fedora45/README.md). A current Bazzite install
must use the matching, qualified package set from the project's approved package
repository, not this retired GitHub Pages setup. No replacement repository is
assumed here. The historical instructions are preserved below for reference.

---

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

`install-lavender.sh` beside this file runs steps 1 to 3: it stops unless the
machine is Fedora 45 with Plasma 6.8.4, adds the repository, layers the
packages, and asks before restarting. Run it from a host terminal.

## 2. Add the test repository

A temporary repository on this repository's GitHub Pages carries all nine
packages: the Lavender workspace from run 48872065727 (develop 01cb72a) and
the Carabiner compositor, session launcher and `lavender-session` from
Carabiner run 48880598509 (develop c25fc84). It is **unsigned**
(`gpgcheck=0`), like the project's other test repositories. A clean Fedora 45
container with Plasma 6.8.4 installed all nine from it on Dec 12 2026.

Pick the file for the Plasma version from step 1:

```
sudo curl -fsSL -o /etc/yum.repos.d/lavender-bazzite-test.repo \
  https://mytop-project.github.io/lavender-workspace/lavender-bazzite-6.8.4.repo
```

(For Plasma 6.8.3, use `lavender-bazzite-6.8.3.repo` instead. Stock Fedora 45
has no 6.8.3 build any more, so that one only fits an image that still holds it.)

The file's contents, if you'd rather write it yourself:

```
[lavender-bazzite-test]
name=Lavender test packages for Bazzite (Plasma 6.8.4, temporary, unsigned)
baseurl=https://mytop-project.github.io/lavender-workspace/bazzite/plasma-6.8.4/$releasever/$basearch/
enabled=1
gpgcheck=0
repo_gpgcheck=0
skip_if_unavailable=0
```

## 3. Layer them

One transaction, so it either all goes in or nothing does. rpm-ostree takes
the remaining dependencies (foot, swaylock, wlroots and so on) from the Fedora
repositories Bazzite already has:

```
rpm-ostree install lavender-workspace lavender-shell lavender-libkworkspace \
  lavender-libtaskmanager lavender-kicker-plugin lavender-screensaver-bridge \
  mytop-compositor mytop-session-common lavender-session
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

The packages also stay available as GitHub Actions artifacts from those two
runs, if the test repository is gone.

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

Once Lavender is uninstalled, also remove the test repository, or later
updates will keep asking it for metadata:
`sudo rm /etc/yum.repos.d/lavender-bazzite-test.repo`.

## 6. When Bazzite updates

Bazzite updates the base image on its own. The layered Lavender packages
require the exact Plasma version, so when the base moves to a new Plasma or
Fedora release, rpm-ostree can't fit them into the new deployment and the
update stops until they match. Either install the Lavender build for the new
version, or uninstall Lavender (step 5), update, and layer again.
