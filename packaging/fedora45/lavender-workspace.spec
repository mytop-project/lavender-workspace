# Lavender's workspace pieces, installed beside stock KDE Plasma.
#
# This spec builds the exact maintained Lavender source revision, then ships
# the five workspace pieces under a private prefix:
#
#   lavender-shell            lavender-shell (plasmashell alias), lock/logout applet   shell/, applets/lock_logout/
#   lavender-libkworkspace    librainbow-workspace + QML        libkworkspace/, components/sessionsprivate/
#   lavender-libtaskmanager   librainbow-taskmanager + QML      libtaskmanager/
#   lavender-kicker-plugin    Rainbow kicker QML module         applets/kicker/
#   lavender-workspace-devel  headers and CMake packages for the Rainbow libraries
#
# Every forked library, QML module, CMake package and applet here has its own Rainbow name
# (com.oniimediaworks.rainbow, shared by Lavender and Lilac), even where the code is KDE's
# with one line changed, so KDE and Lavender coexist on one install (tracker #1013).
# The maintained source tree owns the names; build-lavender-rpms.sh proves
# no name is shared with stock Plasma.
#
# Each piece is its own package at its stock-relative path under the prefix.
# To swap another stock piece for a Lavender fork, add a package that installs
# it there; nothing else changes.
#
# Nothing here uses a stock package name, owns a stock path, or provides a
# stock capability. The build keeps CMAKE_INSTALL_PREFIX=/usr so the binaries
# keep the stock locations of every helper they launch. The files are then
# moved to %%{lavender_prefix}. Lavender's binaries and plugins find the Rainbow
# libraries through RUNPATH, so no LD_LIBRARY_PATH is needed; the Lavender shell
# finds the Rainbow QML modules and applets through its own QML and plugin paths.
#
# The BuildRequires come from the Fedora spec (fedora-buildrequires.inc is
# generated from it by the build script, so they never drift).

%global lavender_prefix /usr/lib/lavender

# The payload is not a system library directory: no soname Provides, no
# build-id links (they live in a shared tree), no debuginfo subpackages.
%global debug_package %{nil}
%global _build_id_links none
%global __provides_exclude_from ^%{lavender_prefix}/.*$
# The Rainbow libraries are found through RUNPATH, not the system linker path, so their
# sonames are neither provided nor required; the subpackages require each other instead.
%global __requires_exclude ^librainbow-(workspace|taskmanager)\\.so.*$

Name:           lavender-workspace
Summary:        Lavender's own workspace pieces, installed beside stock KDE Plasma
Version:        6.8.3
Release:        1.lavender.%{?lavender_build}%{!?lavender_build:1}%{?dist}
License:        BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LGPL-3.0-or-later AND (GPL-2.0-only OR GPL-3.0-only) AND (LGPL-2.1-only OR LGPL-3.0-only) AND MIT
URL:            %{?lavender_workspace_url}%{!?lavender_workspace_url:https://example.invalid/lavender-workspace}

Source0:        %{name}-%{version}.tar.xz
Source1:        lavender-screensaver-bridge

BuildRequires:  wayland-protocols-devel >= 1.42
BuildRequires:  pkgconfig(wlr-protocols)
BuildRequires:  cmake(KF6JobWidgets)
%include %{_sourcedir}/fedora-buildrequires.inc

Requires:       lavender-shell = %{version}-%{release}
Requires:       lavender-libkworkspace = %{version}-%{release}
Requires:       lavender-libtaskmanager = %{version}-%{release}
Requires:       lavender-kicker-plugin = %{version}-%{release}
Requires:       lavender-screensaver-bridge = %{version}-%{release}

%description
Meta package for Lavender's own maintained workspace source fork, built
from its exact Git revision and installed under %{lavender_prefix}.
Stock KDE Plasma is consumed as installed and is not touched. KDE Plasma
retains its upstream credits and licensing.

# The stock packages named in Requires are consumed, not replaced. These pins
# keep each piece on the host's release; a host upgrade needs the matching
# Lavender build (see INSTALL.md).

%package -n lavender-shell
Summary:        Lavender's desktop shell
Requires:       lavender-libkworkspace%{?_isa} = %{version}-%{release}
Requires:       plasma-workspace = %{version}
Requires:       plasma-desktop = %{version}
Requires:       libplasma = %{version}
%description -n lavender-shell
Lavender's shell process with the Mytop adapters, installed under
%{lavender_prefix}/bin. It is started only by the Lavender session.

%package -n lavender-libkworkspace
Summary:        Rainbow session library (librainbow-workspace)
Requires:       libkworkspace6%{?_isa} = %{version}
%description -n lavender-libkworkspace
Rainbow's copy of KDE's session library, with its own library, C++ and QML
names (com.oniimediaworks.rainbow.workspace, com.oniimediaworks.rainbow.sessions),
so it never replaces KDE's libkworkspace6 in any process.

%package -n lavender-libtaskmanager
Summary:        Rainbow task manager library (librainbow-taskmanager)
Requires:       plasma-workspace-libs%{?_isa} = %{version}
Requires:       lavender-libkworkspace%{?_isa} = %{version}-%{release}
%description -n lavender-libtaskmanager
Rainbow's copy of KDE's task manager library, with its own library, C++ and
QML names (com.oniimediaworks.rainbow.taskmanager), so it never replaces KDE's
libtaskmanager in any process.

%package -n lavender-kicker-plugin
Summary:        Rainbow application menu QML module
Requires:       plasma-workspace-libs%{?_isa} = %{version}
Requires:       lavender-libkworkspace%{?_isa} = %{version}-%{release}
%description -n lavender-kicker-plugin
Rainbow's copy of the application menu QML module with the lock action,
as com.oniimediaworks.rainbow.kicker.

%package -n lavender-workspace-devel
Summary:        Headers and CMake packages for the Rainbow libraries
Requires:       lavender-libkworkspace%{?_isa} = %{version}-%{release}
Requires:       lavender-libtaskmanager%{?_isa} = %{version}-%{release}
%description -n lavender-workspace-devel
Headers and the RainbowWorkspace and RainbowTaskManager CMake packages, under
%{lavender_prefix}, for building Rainbow's forks of KDE applets against the
Rainbow libraries.

%package -n lavender-screensaver-bridge
Summary:        Keeps the screen awake for applications that ask, in Lavender
BuildArch:      noarch
Requires:       python3
Requires:       python3-gobject-base
Requires:       plasma-workspace = %{version}
%description -n lavender-screensaver-bridge
Answers org.freedesktop.ScreenSaver on Lavender's own session bus and passes
each request on to Power Devil's inhibitions, because Lavender has no screen
locker hosted inside its compositor to answer it.

%prep
%setup -q -n %{name}-%{version}

%build
%cmake_kf6 \
  -DINSTALL_SDDM_WAYLAND_SESSION:BOOL=OFF \
  -DWITH_X11_SESSION:BOOL=OFF \
  -DGLIBC_LOCALE_GEN:BOOL=OFF \
  -DGLIBC_LOCALE_PREGENERATED:BOOL=ON \
  -DMYTOP_EXT_WORKSPACE:BOOL=ON \
  -DMYTOP_WLR_PROTOCOLS_DIR:PATH=%{_datadir}/wlr-protocols/unstable \
  -DCMAKE_SKIP_INSTALL_RPATH:BOOL=OFF \
  -DCMAKE_INSTALL_RPATH:STRING=%{lavender_prefix}/%{_lib}
%cmake_build

%install
%cmake_install
stage=%{_builddir}/lavender-stage
rm -rf "$stage"
mv %{buildroot} "$stage"
mkdir -p %{buildroot}
lav=%{buildroot}%{lavender_prefix}
take() {
    # take SOURCE-RELATIVE-TO-/usr DEST-RELATIVE-TO-PREFIX
    test -e "$stage/usr/$1"
    install -d "$lav/$(dirname "$2")"
    cp -a "$stage/usr/$1" "$lav/$2"
}
take bin/lavender-shell                  bin/lavender-shell
# Short-term alias for callers that still start KDE's program name (tracker #1036).
ln -s lavender-shell "$lav/bin/plasmashell"
take bin/lavender-adapters-v1            bin/lavender-adapters-v1
for lib in librainbow-workspace librainbow-taskmanager; do
    for f in "$stage"/usr/lib64/$lib.so*; do
        take "lib64/$(basename "$f")" "lib64/$(basename "$f")"
    done
done
for qml in workspace taskmanager kicker shell sessions; do
    take "lib64/qt6/qml/com/oniimediaworks/rainbow/$qml" "lib64/qt6/qml/com/oniimediaworks/rainbow/$qml"
done
take lib64/qt6/plugins/plasma/applets/com.oniimediaworks.lavender.lock_logout.so \
     lib64/qt6/plugins/plasma/applets/com.oniimediaworks.lavender.lock_logout.so
take include/rainbow-workspace                 include/rainbow-workspace
take include/rainbow-taskmanager               include/rainbow-taskmanager
take lib64/cmake/RainbowWorkspace              lib64/cmake/RainbowWorkspace
take lib64/cmake/RainbowTaskManager            lib64/cmake/RainbowTaskManager
# The CMake packages were generated for /usr; point them at the prefix they are installed under.
grep -rlZ '/usr/' "$lav/lib64/cmake" | xargs -0 -r sed -i \
    -e 's|/usr/include/rainbow-|%{lavender_prefix}/include/rainbow-|g' \
    -e 's|/usr/lib64/librainbow-|%{lavender_prefix}/lib64/librainbow-|g'
if grep -rnE 'include/(kworkspace6|taskmanager)\b|libkworkspace6|libtaskmanager\.so|PW::' "$lav/lib64/cmake"; then
    echo 'the Rainbow CMake packages still name a stock KDE library' >&2; exit 1
fi
install -D -m 755 %{SOURCE1} "$lav/libexec/lavender-screensaver-bridge"
install -d "$lav/share/dbus-1/services"
printf '[D-BUS Service]\nName=org.freedesktop.ScreenSaver\nExec=%s/libexec/lavender-screensaver-bridge\n' \
    '%{lavender_prefix}' > "$lav/share/dbus-1/services/org.freedesktop.ScreenSaver.service"
# The shell's own app id (Wayland app_id of its config windows), tracker #1036.
install -d "$lav/share/applications"
printf '[Desktop Entry]\nType=Application\nName=Lavender Shell\nExec=%s/bin/lavender-shell\nIcon=plasmashell\nNoDisplay=true\nOnlyShowIn=Mytop-Lavender;\n' \
    '%{lavender_prefix}' > "$lav/share/applications/com.oniimediaworks.lavender-shell.desktop"
# Where the session script points XDG_CONFIG_DIRS for Lavender-only defaults.
install -d "$lav/etc/xdg" "$lav/share"
# Hide the settings pages that only talk to KWin (Lavender has no KWin).
printf '[KDE Control Module Restrictions]\n' > "$lav/etc/xdg/kdeglobals"
for m in kcm_kwin_effects kcm_kwin_scripts kcm_kwin_virtualdesktops kcm_kwindecoration kcm_kwinoptions kcm_kwinrules kcm_kwinscreenedges kcm_kwinsupportinfo kcm_kwintabbox kcm_kwintouchscreen kcm_kwinxwayland kcm_nightlight kcm_virtualkeyboard; do
    printf '%s=false\n' "$m" >> "$lav/etc/xdg/kdeglobals"
done

# File lists: directories are listed with %%dir so nothing is left unowned.
emit() { # emit PATH-UNDER-PREFIX...
    for p in "$@"; do
        a=$p
        while [ "$a" != . ] && [ "$a" != / ]; do a=$(dirname "$a"); [ "$a" = . ] || echo "%dir %{lavender_prefix}/$a"; done
        if [ -d "$lav/$p" ]; then
            (cd "$lav" && find "$p" -type d | sed 's|^|%dir %{lavender_prefix}/|')
            (cd "$lav" && find "$p" ! -type d | sed 's|^|%{lavender_prefix}/|')
        else
            echo "%{lavender_prefix}/$p"
        fi
    done
}
list() { # list NAME PATH...  (writes %{_builddir}/files-NAME.list)
    name=$1; shift
    { echo "%dir %{lavender_prefix}"; emit "$@"; } | sort -u > %{_builddir}/files-$name.list
}
list shell bin/lavender-shell bin/plasmashell bin/lavender-adapters-v1 lib64/qt6/qml/com/oniimediaworks/rainbow/shell etc/xdg/kdeglobals share/applications/com.oniimediaworks.lavender-shell.desktop \
    lib64/qt6/plugins/plasma/applets/com.oniimediaworks.lavender.lock_logout.so
echo "%dir %{lavender_prefix}/etc" >> %{_builddir}/files-shell.list
echo "%dir %{lavender_prefix}/etc/xdg" >> %{_builddir}/files-shell.list
echo "%dir %{lavender_prefix}/share" >> %{_builddir}/files-shell.list
libs() { # libs NAME LIB QML...
    name=$1 lib=$2; shift 2
    list "$name" "lib64/$lib.so.1" "$@"
    for f in "$lav"/lib64/$lib.so.1.*; do echo "%{lavender_prefix}/lib64/$(basename "$f")" >> %{_builddir}/files-$name.list; done
}
rb=lib64/qt6/qml/com/oniimediaworks/rainbow
libs libkworkspace librainbow-workspace $rb/workspace $rb/sessions
libs libtaskmanager librainbow-taskmanager $rb/taskmanager
list kicker $rb/kicker
list devel include/rainbow-workspace include/rainbow-taskmanager lib64/cmake/RainbowWorkspace lib64/cmake/RainbowTaskManager \
    lib64/librainbow-workspace.so lib64/librainbow-taskmanager.so
list screensaver libexec/lavender-screensaver-bridge share/dbus-1/services/org.freedesktop.ScreenSaver.service
# Nothing may be left behind that no list owns.
(cd %{buildroot} && find . ! -type d | sed 's|^\.||') | sort > %{_builddir}/all.list
cat %{_builddir}/files-*.list | grep -v '^%dir' | sort -u > %{_builddir}/owned.list
diff %{_builddir}/all.list %{_builddir}/owned.list

%check
test -x %{buildroot}%{lavender_prefix}/bin/lavender-shell
test "$(readlink %{buildroot}%{lavender_prefix}/bin/plasmashell)" = lavender-shell
test -x %{buildroot}%{lavender_prefix}/libexec/lavender-screensaver-bridge
python3 -m py_compile %{buildroot}%{lavender_prefix}/libexec/lavender-screensaver-bridge
find %{buildroot} -name __pycache__ -prune -exec rm -rf {} +
test -r %{buildroot}%{lavender_prefix}/bin/lavender-adapters-v1
grep -Fx lavender-adapters-v1 %{buildroot}%{lavender_prefix}/bin/lavender-adapters-v1
# The shell and every plugin find the Rainbow libraries through RUNPATH, never LD_LIBRARY_PATH.
for f in %{buildroot}%{lavender_prefix}/bin/lavender-shell $(find %{buildroot}%{lavender_prefix}/lib64/qt6 -name '*.so'); do
    if readelf -d "$f" | grep -q 'NEEDED.*librainbow-'; then
        readelf -d "$f" | grep -E '(RUNPATH|RPATH).*\[%{lavender_prefix}/%{_lib}\]' >/dev/null ||
            { echo "no RUNPATH to %{lavender_prefix}/%{_lib}: $f" >&2; exit 1; }
    fi
done
# No stock library name is left in anything shipped.
if find %{buildroot}%{lavender_prefix} -type f -exec readelf -d {} \; 2>/dev/null | grep -E 'NEEDED.*(libkworkspace6|libtaskmanager\.so)'; then
    echo 'a shipped binary still links a stock KDE workspace library' >&2; exit 1
fi
# Nothing outside the private prefix and the package's license directory.
bad=$(find %{buildroot} ! -type d | grep -v '^%{buildroot}%{lavender_prefix}/' || :)
test -z "$bad" || { printf 'Outside the Lavender prefix:\n%s\n' "$bad" >&2; exit 1; }

%files
%license LICENSES

%files -n lavender-shell -f %{_builddir}/files-shell.list
%license LICENSES

%files -n lavender-libkworkspace -f %{_builddir}/files-libkworkspace.list
%license LICENSES

%files -n lavender-libtaskmanager -f %{_builddir}/files-libtaskmanager.list
%license LICENSES

%files -n lavender-kicker-plugin -f %{_builddir}/files-kicker.list
%license LICENSES

%files -n lavender-workspace-devel -f %{_builddir}/files-devel.list
%license LICENSES

%files -n lavender-screensaver-bridge -f %{_builddir}/files-screensaver.list
%license LICENSES

%changelog
* Mon Dec 21 2026 Droidtop development <droidtop-development@users.noreply.github.com> - 6.8.4-1.lavender.1
- Give the forked libraries, QML modules, CMake packages and the lock/logout
  applet their own Rainbow names, find them through RUNPATH, and ship headers
  and CMake packages in lavender-workspace-devel (tracker #1013).
* Thu Dec 03 2026 Droidtop development <droidtop-development@users.noreply.github.com> - 6.8.3-1.lavender.1
- Package the shell, session library, task manager library and menu plugin
  as separate packages under /usr/lib/lavender.
