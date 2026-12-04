# Lavender's workspace pieces, installed beside stock KDE Plasma.
#
# This spec builds the Fedora plasma-workspace sources with the Mytop source
# patch, then ships only the five patched pieces, under a private prefix:
#
#   lavender-shell            plasmashell            shell/
#   lavender-libkworkspace    libkworkspace6 + QML   libkworkspace/
#   lavender-libtaskmanager   libtaskmanager + QML   libtaskmanager/
#   lavender-kicker-plugin    private.kicker QML     applets/kicker/
#
# Each piece is its own package at its stock-relative path under the prefix.
# To swap another stock piece for a Lavender fork, add a package that installs
# it there; nothing else changes.
#
# Nothing here uses a stock package name, owns a stock path, or provides a
# stock capability. The build keeps CMAKE_INSTALL_PREFIX=/usr so the binaries
# keep the stock locations of every helper they launch. The files are then
# moved to %%{lavender_prefix}; the Lavender session selects them with PATH,
# LD_LIBRARY_PATH and QML_IMPORT_PATH, and no other session sees them.
#
# The BuildRequires come from the Fedora spec (fedora-buildrequires.inc is
# generated from it by the build script, so they never drift).

%global lavender_prefix /usr/lib/lavender
%global stock_source    plasma-workspace

# The payload is not a system library directory: no soname Provides, no
# build-id links (they live in a shared tree), no debuginfo subpackages.
%global debug_package %{nil}
%global _build_id_links none
%global __provides_exclude_from ^%{lavender_prefix}/.*$

Name:           lavender-workspace
Summary:        Lavender's own workspace pieces, installed beside stock KDE Plasma
Version:        6.8.3
Release:        1.lavender.%{?lavender_build}%{!?lavender_build:1}%{?dist}
License:        BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LGPL-3.0-or-later AND (GPL-2.0-only OR GPL-3.0-only) AND (LGPL-2.1-only OR LGPL-3.0-only) AND MIT
URL:            %{?lavender_workspace_url}%{!?lavender_workspace_url:https://example.invalid/lavender-workspace}

Source0:        %{stock_source}-%{version}.tar.xz
Patch108:       lavender-workspace-mytop.patch
Source1:        lavender-screensaver-bridge

BuildRequires:  wayland-protocols-devel >= 1.42
BuildRequires:  pkgconfig(wlr-protocols)
%include %{_sourcedir}/fedora-buildrequires.inc

Requires:       lavender-shell = %{version}-%{release}
Requires:       lavender-libkworkspace = %{version}-%{release}
Requires:       lavender-libtaskmanager = %{version}-%{release}
Requires:       lavender-kicker-plugin = %{version}-%{release}
Requires:       lavender-screensaver-bridge = %{version}-%{release}

%description
Meta package for Lavender's own workspace pieces, built from KDE Plasma
Workspace sources with the Mytop patch and installed under %{lavender_prefix}.
Stock KDE Plasma is consumed as installed and is not touched. KDE Plasma
retains its upstream credits and licensing.

# The stock packages named in Requires are consumed, not replaced. These pins
# keep each piece on the host's release; a host upgrade needs the matching
# Lavender build (see INSTALL.md).

%package -n lavender-shell
Summary:        Lavender's desktop shell
Requires:       plasma-workspace = %{version}
Requires:       plasma-desktop = %{version}
Requires:       libplasma = %{version}
%description -n lavender-shell
Lavender's shell process with the Mytop adapters, installed under
%{lavender_prefix}/bin. It is started only by the Lavender session.

%package -n lavender-libkworkspace
Summary:        Lavender's session library
Requires:       libkworkspace6%{?_isa} = %{version}
%description -n lavender-libkworkspace
Lavender's copy of the session library and its QML module, found only through
the Lavender session's LD_LIBRARY_PATH and QML_IMPORT_PATH.

%package -n lavender-libtaskmanager
Summary:        Lavender's task manager library
Requires:       plasma-workspace-libs%{?_isa} = %{version}
%description -n lavender-libtaskmanager
Lavender's copy of the task manager library and its QML module, found only
through the Lavender session's LD_LIBRARY_PATH and QML_IMPORT_PATH.

%package -n lavender-kicker-plugin
Summary:        Lavender's application menu plugin
Requires:       plasma-workspace-libs%{?_isa} = %{version}
%description -n lavender-kicker-plugin
Lavender's copy of the application menu QML plugin with the lock action.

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
%autosetup -p1 -n %{stock_source}-%{version}

%build
%cmake_kf6 \
  -DINSTALL_SDDM_WAYLAND_SESSION:BOOL=OFF \
  -DWITH_X11_SESSION:BOOL=OFF \
  -DGLIBC_LOCALE_GEN:BOOL=OFF \
  -DGLIBC_LOCALE_PREGENERATED:BOOL=ON \
  -DMYTOP_EXT_WORKSPACE:BOOL=ON \
  -DMYTOP_WLR_PROTOCOLS_DIR:PATH=%{_datadir}/wlr-protocols/unstable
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
take bin/plasmashell                     bin/plasmashell
take bin/lavender-adapters-v1            bin/lavender-adapters-v1
for lib in libkworkspace6 libtaskmanager; do
    for f in "$stage"/usr/lib64/$lib.so.6*; do
        take "lib64/$(basename "$f")" "lib64/$(basename "$f")"
    done
done
for qml in org/kde/kworkspace org/kde/taskmanager org/kde/plasma/private/kicker org/kde/plasma/shell; do
    take "lib64/qt6/qml/$qml" "lib64/qt6/qml/$qml"
done
install -D -m 755 %{SOURCE1} "$lav/libexec/lavender-screensaver-bridge"
install -d "$lav/share/dbus-1/services"
printf '[D-BUS Service]\nName=org.freedesktop.ScreenSaver\nExec=%s/libexec/lavender-screensaver-bridge\n' \
    '%{lavender_prefix}' > "$lav/share/dbus-1/services/org.freedesktop.ScreenSaver.service"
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
list shell bin/plasmashell bin/lavender-adapters-v1 lib64/qt6/qml/org/kde/plasma/shell etc/xdg/kdeglobals
echo "%dir %{lavender_prefix}/etc" >> %{_builddir}/files-shell.list
echo "%dir %{lavender_prefix}/etc/xdg" >> %{_builddir}/files-shell.list
echo "%dir %{lavender_prefix}/share" >> %{_builddir}/files-shell.list
libs() { # libs NAME LIB QML
    list "$1" "lib64/$2.so.6" "$3"
    for f in "$lav"/lib64/$2.so.6.*; do echo "%{lavender_prefix}/lib64/$(basename "$f")" >> %{_builddir}/files-$1.list; done
}
libs libkworkspace libkworkspace6 lib64/qt6/qml/org/kde/kworkspace
libs libtaskmanager libtaskmanager lib64/qt6/qml/org/kde/taskmanager
list kicker lib64/qt6/qml/org/kde/plasma/private/kicker
list screensaver libexec/lavender-screensaver-bridge share/dbus-1/services/org.freedesktop.ScreenSaver.service
# Nothing may be left behind that no list owns.
(cd %{buildroot} && find . ! -type d | sed 's|^\.||') | sort > %{_builddir}/all.list
cat %{_builddir}/files-*.list | grep -v '^%dir' | sort -u > %{_builddir}/owned.list
diff %{_builddir}/all.list %{_builddir}/owned.list

%check
test -x %{buildroot}%{lavender_prefix}/bin/plasmashell
test -x %{buildroot}%{lavender_prefix}/libexec/lavender-screensaver-bridge
python3 -m py_compile %{buildroot}%{lavender_prefix}/libexec/lavender-screensaver-bridge
find %{buildroot} -name __pycache__ -prune -exec rm -rf {} +
test -r %{buildroot}%{lavender_prefix}/bin/lavender-adapters-v1
grep -Fx lavender-adapters-v1 %{buildroot}%{lavender_prefix}/bin/lavender-adapters-v1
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

%files -n lavender-screensaver-bridge -f %{_builddir}/files-screensaver.list
%license LICENSES

%changelog
* Thu Dec 03 2026 Droidtop development <droidtop-development@users.noreply.github.com> - 6.8.3-1.lavender.1
- Package the shell, session library, task manager library and menu plugin
  as separate packages under /usr/lib/lavender.
