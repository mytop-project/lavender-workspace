#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-2.0-or-later
# Run against the exact installed Rainbow Workspace package in a disposable native Linux CI container.
set -euo pipefail
mode=${1:?absent, present, standalone-fixture or standalone}
[[ $mode = absent || $mode = present || $mode = standalone-fixture || $mode = standalone ]]
prefix=${2:-/usr/lib/lavender}
libdir=/usr/lib/lavender/lib64
if [[ $prefix = /usr ]]; then libdir=/usr/lib; fi
source=$(cd -- "$(dirname -- "$0")/atl-app-info" && pwd)
work=$(mktemp -d "${RUNNER_TEMP:-/tmp}/rainbow-atl-app-info.XXXXXX")
trap 'rm -rf "$work"' EXIT
cmake -S "$source" -B "$work/build" -G Ninja -DCMAKE_PREFIX_PATH="$prefix"
cmake --build "$work/build" -j2
probe="$work/build/rainbow-atl-app-info-probe"
ldd "$probe" | grep -F "$libdir/librainbow-workspace.so.1"
export HOME="$work/home" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_CONFIG_HOME="$work/config"
export XDG_DATA_DIRS=/usr/share QT_QPA_PLATFORM=offscreen
mkdir -p "$HOME" "$XDG_DATA_HOME/applications" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$work/bin"
# Deliberately reuse the identical desktop ID for two valid ATL identities, as a stale menu could.
entry="$XDG_DATA_HOME/applications/org.example.App.p_work.desktop"
cat > "$XDG_DATA_HOME/applications/org.example.Unmarked.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Unmarked
Exec=/bin/true
StartupWMClass=org.example.Unmarked
DESKTOP
cat > "$XDG_DATA_HOME/applications/org.example.Conflicting.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Conflicting provider
Exec=/bin/true
StartupWMClass=org.example.Conflicting
X-Rainbow-Android-App=true
X-Flatpak=org.example.Conflicting
DESKTOP
# The actual native Settings list is verified before replacing only the executable with an argument
# recorder for the exact shared open() dispatch fixture. There is no desktop or Android data here.
for profile in personal work; do
    cat > "$entry" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Android probe
Exec=/bin/true
StartupWMClass=org.example.App.p_work
X-Rainbow-Android-App=true
DESKTOP
    if [[ $profile = work ]]; then printf 'X-Rainbow-Android-Profile=work\n' >> "$entry"; fi
    kbuildsycoca6 --noincremental
    if [[ $mode = present || $mode = standalone ]]; then dbus-run-session -- "$probe" present "$profile"; fi
    cat > "$work/bin/lavender-settings" <<'WRAPPER'
#!/bin/sh
if [ "$1" = --list ]; then
    test "${FIXTURE_HAS_MODULE:-}" != true || printf 'kcm_rainbow_android_apps - Android apps\n'
    exit 0
fi
printf '%s\n' "$@" > "$FIXTURE_RECEIPT"
WRAPPER
    cat > "$work/bin/rainbow-android-apps" <<'WRAPPER'
#!/bin/sh
if [ "$1" = --help ]; then
    printf '  --app <package>  Open app.\n'
    test "${FIXTURE_STANDALONE_PROFILE:-}" != true || printf '  --profile <profile>  Select profile.\n'
    exit 0
fi
printf '%s\n' "$@" > "$FIXTURE_RECEIPT"
WRAPPER
    chmod +x "$work/bin/lavender-settings" "$work/bin/rainbow-android-apps"
    export FIXTURE_RECEIPT="$work/launch.txt"
    rm -f "$FIXTURE_RECEIPT"
    PATH="$work/bin:$PATH" dbus-run-session -- "$probe" absent "$profile"
    test ! -e "$FIXTURE_RECEIPT"
    if [[ $mode = present ]]; then
        # If both providers are present, Lavender's native KCM remains preferred.
        FIXTURE_HAS_MODULE=true FIXTURE_STANDALONE_PROFILE=true PATH="$work/bin:$PATH" dbus-run-session -- "$probe" open "$profile"
        for n in {1..40}; do test ! -s "$FIXTURE_RECEIPT" || break; sleep 0.05; done
        expected_package=org.example.App
        if [[ $profile = personal ]]; then expected_package=org.example.App.p_work; fi
        printf '%s\n' kcm_rainbow_android_apps --args "$profile $expected_package" | diff - "$FIXTURE_RECEIPT"
    elif [[ $mode = standalone || $mode = standalone-fixture ]]; then
        FIXTURE_STANDALONE_PROFILE=true PATH="$work/bin:$PATH" dbus-run-session -- "$probe" open "$profile"
        for n in {1..40}; do test ! -s "$FIXTURE_RECEIPT" || break; sleep 0.05; done
        expected_package=org.example.App
        if [[ $profile = personal ]]; then expected_package=org.example.App.p_work; fi
        printf '%s\n' --profile "$profile" --app "$expected_package" | diff - "$FIXTURE_RECEIPT"
    else
        # A launcher advertising the name alone cannot opt in an absent/old unmarked plugin.
        FIXTURE_HAS_MODULE=true PATH="$work/bin:$PATH" dbus-run-session -- "$probe" absent "$profile"
        test ! -e "$FIXTURE_RECEIPT"
    fi
    rm -f "$entry"
done
