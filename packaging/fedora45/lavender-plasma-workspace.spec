# Lavender's patched Plasma Workspace pieces, installed beside stock Plasma.
#
# This spec builds the Fedora plasma-workspace sources with the Mytop source
# patch, then ships only the five patched pieces, under a private prefix:
#
#   plasmashell                      shell/              (ShellCorona, adapters)
#   libkworkspace6 + QML plugin      libkworkspace/      (private lock action)
#   libtaskmanager + QML plugin      libtaskmanager/     (wlr/ext task models)
#   org.kde.plasma.private.kicker    applets/kicker/     (lock action)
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
%global upstream_name   plasma-workspace

# The payload is not a system library directory: no soname Provides, no
# build-id links (they live in a shared tree), no debuginfo subpackages.
%global debug_package %{nil}
%global _build_id_links none
%global __provides_exclude_from ^%{lavender_prefix}/.*$

Name:           lavender-plasma-workspace
Summary:        Lavender's patched Plasma shell, installed beside stock Plasma
Version:        6.8.3
Release:        1.lavender.%{?lavender_build}%{!?lavender_build:1}%{?dist}
License:        BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LGPL-3.0-or-later AND (GPL-2.0-only OR GPL-3.0-only) AND (LGPL-2.1-only OR LGPL-3.0-only) AND MIT
URL:            https://github.com/mytop-project/plasma-workspace

Source0:        %{upstream_name}-%{version}.tar.xz
Patch108:       plasma-workspace-6.8.1-mytop.patch

BuildRequires:  wayland-protocols-devel >= 1.42
BuildRequires:  pkgconfig(wlr-protocols)
%include %{_sourcedir}/fedora-buildrequires.inc

# Stock Plasma is consumed unchanged. These pins keep the private shell and
# the host's Plasma on the same release; a host upgrade needs the matching
# Lavender build (see INSTALL.md).
Requires:       plasma-workspace = %{version}
Requires:       plasma-desktop = %{version}
Requires:       libplasma = %{version}
Requires:       %{name}-libs%{?_isa} = %{version}-%{release}

%description
Plasma Workspace's shell, session library, task manager library and launcher
plugin with the Mytop adapters, packaged for Lavender. Files live under
%{lavender_prefix}. Stock Plasma owns the same upstream names elsewhere and
is not touched. KDE Plasma retains its upstream credits and licensing.

%package libs
Summary:        Lavender's private session and task manager libraries
Requires:       plasma-workspace-libs%{?_isa} = %{version}

%description libs
Private copies of libkworkspace6 and libtaskmanager and their QML plugins.
They are found only through the Lavender session's LD_LIBRARY_PATH and
QML_IMPORT_PATH.

%prep
%autosetup -p1 -n %{upstream_name}-%{version}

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
take bin/plasmashell.mytop-adapters-v1   bin/plasmashell.mytop-adapters-v1
for lib in libkworkspace6 libtaskmanager; do
    for f in "$stage"/usr/lib64/$lib.so.6*; do
        take "lib64/$(basename "$f")" "lib64/$(basename "$f")"
    done
done
for qml in org/kde/kworkspace org/kde/taskmanager org/kde/plasma/private/kicker org/kde/plasma/shell; do
    take "lib64/qt6/qml/$qml" "lib64/qt6/qml/$qml"
done
# Where the session script points XDG_CONFIG_DIRS for Lavender-only defaults.
install -d "$lav/etc/xdg" "$lav/share"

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
{
    echo "%dir %{lavender_prefix}"
    emit bin/plasmashell bin/plasmashell.mytop-adapters-v1 \
        lib64/qt6/qml/org/kde/plasma/private/kicker lib64/qt6/qml/org/kde/plasma/shell
    echo "%dir %{lavender_prefix}/etc"
    echo "%dir %{lavender_prefix}/etc/xdg"
    echo "%dir %{lavender_prefix}/share"
} | sort -u > %{_builddir}/files-main.list
{
    echo "%dir %{lavender_prefix}"
    emit lib64/libkworkspace6.so.6 lib64/libtaskmanager.so.6 \
        lib64/qt6/qml/org/kde/kworkspace lib64/qt6/qml/org/kde/taskmanager
    for f in "$lav"/lib64/lib*.so.6.*; do echo "%{lavender_prefix}/lib64/$(basename "$f")"; done
} | sort -u > %{_builddir}/files-libs.list
# Nothing may be left behind that no list owns.
(cd %{buildroot} && find . ! -type d | sed 's|^\.||') | sort > %{_builddir}/all.list
cat %{_builddir}/files-main.list %{_builddir}/files-libs.list | grep -v '^%dir' | sort -u > %{_builddir}/owned.list
diff %{_builddir}/all.list %{_builddir}/owned.list

%check
test -x %{buildroot}%{lavender_prefix}/bin/plasmashell
test -r %{buildroot}%{lavender_prefix}/bin/plasmashell.mytop-adapters-v1
grep -Fx mytop-plasma-adapters-v1 %{buildroot}%{lavender_prefix}/bin/plasmashell.mytop-adapters-v1
# Nothing outside the private prefix and the package's license directory.
bad=$(find %{buildroot} ! -type d | grep -v '^%{buildroot}%{lavender_prefix}/' || :)
test -z "$bad" || { printf 'Outside the Lavender prefix:\n%s\n' "$bad" >&2; exit 1; }

%files -f %{_builddir}/files-main.list
%license LICENSES

%files libs -f %{_builddir}/files-libs.list
%license LICENSES

%changelog
* Thu Dec 03 2026 Droidtop development <droidtop-development@users.noreply.github.com> - 6.8.3-1.lavender.1
- Package the patched Plasma shell and libraries under /usr/lib/lavender so
  Lavender installs beside stock Plasma.
