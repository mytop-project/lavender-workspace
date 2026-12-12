#!/usr/bin/env bash
# Layer Lavender onto Bazzite from the temporary test repository.
# Steps 1-3 of packaging/bazzite/INSTALL.md. Run it on the Bazzite host,
# from a normal terminal (not inside a distrobox). It asks before restarting.
set -euo pipefail

WANT_FEDORA=45
WANT_PLASMA=6.8.4
REPO_URL="https://mytop-project.github.io/lavender-workspace/lavender-bazzite-${WANT_PLASMA}.repo"
REPO_FILE=/etc/yum.repos.d/lavender-bazzite-test.repo
PACKAGES=(lavender-workspace lavender-shell lavender-libkworkspace
  lavender-libtaskmanager lavender-kicker-plugin lavender-screensaver-bridge
  mytop-compositor mytop-session-common lavender-session)

stop() { echo "Stopped: $*" >&2; exit 1; }

# 1. Check that this machine matches.
if [[ -e /run/.containerenv || -e /.dockerenv || -n ${CONTAINER_ID:-} ]]; then
  stop "this is running inside a container. Open a host terminal and run it there."
fi
command -v rpm-ostree >/dev/null || stop "rpm-ostree isn't here, so this isn't an image-based system like Bazzite."

. /etc/os-release
[[ ${VERSION_ID:-} == "$WANT_FEDORA" ]] || stop "this is Fedora ${VERSION_ID:-unknown}; the packages need Fedora $WANT_FEDORA."

for p in plasma-workspace plasma-desktop libplasma; do
  v=$(rpm -q --qf '%{VERSION}' "$p" 2>/dev/null) || stop "$p isn't installed, so this isn't a KDE image."
  [[ $v == "$WANT_PLASMA" ]] || stop "$p is $v; these packages need Plasma $WANT_PLASMA exactly."
done
echo "Fedora $VERSION_ID with Plasma $WANT_PLASMA: matches."

if rpm-ostree status --json | grep -q '"staged" *: *true'; then
  stop "an update is waiting for a restart. Restart into it first, then run this again."
fi

# 2. Add the test repository (unsigned, temporary).
echo "Adding $REPO_FILE (needs your password)."
sudo curl -fsSL -o "$REPO_FILE" "$REPO_URL"
cat "$REPO_FILE"

# 3. Layer everything in one transaction.
rpm-ostree install "${PACKAGES[@]}"

if [[ -e $HOME/.gtkrc-2.0 && ! -e $HOME/.gtkrc-2.0.before-lavender ]]; then
  cp -a "$HOME/.gtkrc-2.0" "$HOME/.gtkrc-2.0.before-lavender"
  echo "Backed up ~/.gtkrc-2.0 to ~/.gtkrc-2.0.before-lavender."
fi

echo
echo "Lavender is layered. It takes effect after a restart; then pick the Lavender session at login."
echo "To undo later: rpm-ostree rollback, then restart (see INSTALL.md step 5)."
read -r -p "Restart now? [y/N] " answer
if [[ $answer == [yY] || $answer == [yY][eE][sS] ]]; then
  systemctl reboot
else
  echo "Not restarting. Run 'systemctl reboot' when you're ready."
fi
