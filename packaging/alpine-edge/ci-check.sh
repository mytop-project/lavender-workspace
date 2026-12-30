#!/bin/sh
# Qualify the two built packages in a second, fresh Alpine edge container, with native apk, next to
# the complete stock Plasma workspace package set. Runs as root inside the container.
#   /in   read-only: packaging/alpine-edge/
#   /out  read-write: holds repo/onii/<arch>/, signing-key/*.rsa.pub, build-receipt.txt from the
#         build job; receives qualification-receipt.txt
# Every check fails closed. Nothing here claims more than it measures: it lists files, provides,
# sonames, imported targets and one linked call, not binary compatibility with anything else.
set -eu

. /in/packaging/alpine-edge/pins.env
rc=/out/build-receipt.txt
# shellcheck disable=SC1090
getr() { sed -n "s/^$1=//p" "$rc" | head -1; }
arch=$(apk --print-arch)
[ "$arch" = "$(getr arch)" ] || { echo "receipt arch $(getr arch) differs from $arch" >&2; exit 1; }
pkgver=$(getr source_version)
pkgfull=$(getr package_version)
q=/out/qualification-receipt.txt
: > "$q"
note() { printf '%s\n' "$*" | tee -a "$q"; }
fail() { printf 'FAIL: %s\n' "$*" >&2; printf 'FAIL: %s\n' "$*" >> "$q"; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cat /etc/apk/repositories
cp /out/signing-key/*.rsa.pub /etc/apk/keys/
apk update
apk upgrade
ours="onii-rainbow-workspace onii-rainbow-workspace-dev"
repo=/out/repo/onii

# installed_version NAME: version-release of the repository candidate or installed package.
repo_version() {
    line=$(apk policy "$1" | sed -n '2{s/^[[:space:]]*//; s/:$//; p;}')
    [ -n "$line" ] || fail "package $1 not found in edge"
    printf '%s\n' "$line"
}

note "arch=$arch"
note "alpine_release=$(cat /etc/alpine-release)"
note "source_sha=$(getr source_sha)"
note "source_version=$pkgver"
note "package_version=$pkgfull"
note "build_receipt_sha256=$(sha256sum "$rc" | cut -d' ' -f1)"

# --- Reference versions of stock Alpine edge ------------------------------------------------
check_pin() { # NAME EXPECTED [exact|prefix]
    got=$(repo_version "$1")
    if [ "${3:-exact}" = exact ]; then [ "$got" = "$2" ] || fail "$1 is $got in edge, pin is $2"; else
        [ "${got%-r*}" = "$2" ] || fail "$1 is $got in edge, pin is $2"; fi
    note "stock $1=$got (pin $2)"
}
check_pin plasma-workspace "$ALPINE_PLASMA_WORKSPACE_VERSION"
check_pin plasma-mobile "$ALPINE_PLASMA_MOBILE_VERSION"
check_pin qt6-qtbase "$ALPINE_QT_VERSION" version
check_pin qt6-qtdeclarative "$ALPINE_QT_VERSION" version
for k in kcoreaddons kconfig kitemmodels; do check_pin "$k" "$ALPINE_KF6_VERSION" version; done
check_pin extra-cmake-modules "$ALPINE_ECM_VERSION" version
# The source's declared minimums must be met by that reference toolchain.
vge() { [ "$(apk version -t "$1" "$2")" != "<" ]; }
vge "$ALPINE_QT_VERSION" "$(getr source_qt_min)" || fail "Qt $ALPINE_QT_VERSION below source minimum $(getr source_qt_min)"
vge "$ALPINE_KF6_VERSION" "$(getr source_kf6_min)" || fail "KF6 $ALPINE_KF6_VERSION below source minimum $(getr source_kf6_min)"
# The build used these exact versions.
[ "$(getr build_qt6_qtbase)" = "$(repo_version qt6-qtbase)" ] || fail 'Qt changed in edge between build and qualification'
[ "$(getr build_kcoreaddons)" = "$(repo_version kcoreaddons)" ] || fail 'KF6 changed in edge between build and qualification'

# Native installed stock core/development/mobile packages, from the reviewed official release.
# Never source a third-party APKBUILD. Optional debug/doc packages are not needed to prove co-installation.
stock_set="plasma-workspace plasma-workspace-libs plasma-workspace-dev plasma-mobile"
note "stock_package_set=$stock_set"
apk add "plasma-workspace=$ALPINE_PLASMA_WORKSPACE_VERSION" \
    "plasma-workspace-libs=$ALPINE_PLASMA_WORKSPACE_VERSION" \
    "plasma-workspace-dev=$ALPINE_PLASMA_WORKSPACE_VERSION" \
    "plasma-mobile=$ALPINE_PLASMA_MOBILE_VERSION"
for p in $stock_set; do apk info -L "$p" | grep -v ' contains:$' | grep . | sort > "$work/stock-files.$p" || true; done
cat "$work"/stock-files.* | sort -u > "$work/stock-files"
[ -s "$work/stock-files" ] || fail 'no stock files listed'
apk info -P $stock_set 2>/dev/null | grep -vE ' provides:$|^$' | sed 's/[=<>~].*//' | sort -u > "$work/stock-provides"
: >> "$work/stock-provides"
for p in $stock_set; do echo "$p"; done >> "$work/stock-provides"
sort -u -o "$work/stock-provides" "$work/stock-provides"

# shellcheck disable=SC2086
apk add -X "$repo" "onii-rainbow-workspace=$pkgfull" "onii-rainbow-workspace-dev=$pkgfull"
apk info -v | sort > "$work/installed-packages"
for p in $ours; do
    grep -Fxq "$p-$pkgfull" "$work/installed-packages" || fail "$p is not version $pkgfull"
done
# shellcheck disable=SC2086
for p in $stock_set; do apk info -e "$p" >/dev/null || fail "stock package $p was removed or replaced"; done

# --- Exact package files ---------------------------------------------------------------
files_of() { apk info -L "$1" | grep -v ' contains:$' | grep . | sort; }
files_of onii-rainbow-workspace > "$work/main-files"
files_of onii-rainbow-workspace-dev > "$work/dev-files"
cat "$work/main-files" "$work/dev-files" | sort -u > "$work/our-files"
q_base='usr/lib/qt6/qml/com/oniimediaworks/rainbow'

bad=$(grep -Ev -e '^usr/lib/librainbow-(workspace|taskmanager)\.so\.1(\.0\.0)?$' \
    -e "^$q_base/(workspace|taskmanager|sessions)/.+" \
    -e '^usr/share/licenses/onii-rainbow-workspace/.+' "$work/main-files" || true)
[ -z "$bad" ] || fail "unexpected files in onii-rainbow-workspace: $bad"
bad=$(grep -Ev -e '^usr/lib/librainbow-(workspace|taskmanager)\.so$' \
    -e '^usr/include/rainbow-(workspace|taskmanager)/.+' \
    -e '^usr/lib/cmake/Rainbow(Workspace|TaskManager)/.+' "$work/dev-files" || true)
[ -z "$bad" ] || fail "unexpected files in onii-rainbow-workspace-dev: $bad"
for f in usr/lib/librainbow-workspace.so.1 usr/lib/librainbow-workspace.so.1.0.0 \
    usr/lib/librainbow-taskmanager.so.1 usr/lib/librainbow-taskmanager.so.1.0.0 \
    "$q_base/workspace/qmldir" "$q_base/taskmanager/qmldir" "$q_base/sessions/qmldir" \
    usr/share/licenses/onii-rainbow-workspace/LGPL-2.0-or-later.txt; do
    grep -qx "$f" "$work/main-files" || fail "onii-rainbow-workspace lacks $f"
done
for f in usr/lib/librainbow-workspace.so usr/lib/librainbow-taskmanager.so \
    usr/include/rainbow-workspace/applicationmanagement.h usr/include/rainbow-workspace/kworkspace_export.h \
    usr/include/rainbow-taskmanager/tasksmodel.h usr/include/rainbow-taskmanager/taskmanager_export.h \
    usr/lib/cmake/RainbowWorkspace/RainbowWorkspaceConfig.cmake usr/lib/cmake/RainbowWorkspace/RainbowWorkspaceConfigVersion.cmake \
    usr/lib/cmake/RainbowWorkspace/RainbowWorkspaceLibraryTargets.cmake \
    usr/lib/cmake/RainbowTaskManager/RainbowTaskManagerConfig.cmake usr/lib/cmake/RainbowTaskManager/RainbowTaskManagerConfigVersion.cmake \
    usr/lib/cmake/RainbowTaskManager/RainbowTaskManagerLibraryTargets.cmake; do
    grep -qx "$f" "$work/dev-files" || fail "onii-rainbow-workspace-dev lacks $f"
done
# Each QML module has its plugin library and declares its own URI.
for m in workspace taskmanager sessions; do
    grep -qE "^$q_base/$m/.+\.so$" "$work/main-files" || fail "QML module $m has no plugin library"
    grep -qx "module com.oniimediaworks.rainbow.$m" "/$q_base/$m/qmldir" || fail "qmldir of $m does not declare com.oniimediaworks.rainbow.$m"
done
note 'files: onii-rainbow-workspace and -dev contain exactly the expected library, QML, header, CMake and license paths'
sed 's/^/file /' "$work/our-files" >> "$q"

# --- No stock overlap: files, package names, Provides ---------------------------------------
overlap=$(comm -12 "$work/our-files" "$work/stock-files")
[ -z "$overlap" ] || fail "files shared with stock packages: $overlap"
for p in $ours; do
    apk info -P "$p" | grep -vE ' provides:$|^$' | sort > "$work/provides.$p"
done
cat "$work"/provides.onii-* | sort -u > "$work/our-provides"
{ for p in $ours; do echo "$p"; done; sed 's/[=<>~].*//' "$work/our-provides"; } | sort -u > "$work/our-provide-names"
overlap=$(comm -12 "$work/our-provide-names" "$work/stock-provides")
[ -z "$overlap" ] || fail "Provides or package names shared with stock: $overlap"
# Alpine derives the actual versioned Provides; compare capability names and verify ELF SONAME below.
grep -q '^so:librainbow-workspace.so.1=' "$work/our-provides" || fail 'missing workspace soname provide'
grep -q '^so:librainbow-taskmanager.so.1=' "$work/our-provides" || fail 'missing task manager soname provide'
note 'provides:'
sed 's/^/provide /' "$work/our-provides" >> "$q"

# --- Actual ELF sonames ----------------------------------------------------------------------
apk add binutils >/dev/null
soname() { readelf -d "$1" | sed -n 's/.*(SONAME).*\[\(.*\)\]/\1/p'; }
[ "$(soname /usr/lib/librainbow-workspace.so.1.0.0)" = librainbow-workspace.so.1 ] || fail 'librainbow-workspace SONAME is wrong'
[ "$(soname /usr/lib/librainbow-taskmanager.so.1.0.0)" = librainbow-taskmanager.so.1 ] || fail 'librainbow-taskmanager SONAME is wrong'
[ "$(readlink -f /usr/lib/librainbow-workspace.so)" = /usr/lib/librainbow-workspace.so.1.0.0 ] || fail 'librainbow-workspace.so is not the soname link'
[ "$(readlink -f /usr/lib/librainbow-taskmanager.so)" = /usr/lib/librainbow-taskmanager.so.1.0.0 ] || fail 'librainbow-taskmanager.so is not the soname link'
: > "$work/stock-sonames"
while IFS= read -r f; do
    case $f in *.so|*.so.*) [ -f "/$f" ] && [ ! -L "/$f" ] && soname "/$f" >> "$work/stock-sonames" ;; esac
done < "$work/stock-files"
sort -u -o "$work/stock-sonames" "$work/stock-sonames"
if grep -Fxe librainbow-workspace.so.1 -e librainbow-taskmanager.so.1 "$work/stock-sonames"; then fail 'soname shared with a stock library'; fi
note "stock ELF sonames compared: $(wc -l < "$work/stock-sonames")"
# No shipped ELF links stock KDE copies or carries a build-directory runpath.
while IFS= read -r f; do
    case $f in *.so|*.so.*) [ -f "/$f" ] && [ ! -L "/$f" ] || continue ;; *) continue ;; esac
    if readelf -d "/$f" | grep -E 'NEEDED.*(libkworkspace6|libtaskmanager\.so)'; then fail "$f links a stock KDE workspace library"; fi
    if readelf -d "/$f" | grep -E '(RPATH|RUNPATH).*(/build|/home|/tmp)'; then fail "$f has a build-directory path"; fi
    note "elf $f soname=$(soname "/$f") needs=$(readelf -d "/$f" | sed -n 's/.*(NEEDED).*\[\(librainbow-[^]]*\)\]/\1/p' | tr '\n' ' ')"
done < "$work/main-files"
for m in workspace taskmanager sessions; do
    plugin=$(grep -E "^$q_base/$m/.+\.so$" "$work/main-files" | head -1)
    note "qml-plugin $m=$plugin"
done
readelf -d "/$(grep -E "^$q_base/sessions/.+\.so$" "$work/main-files" | head -1)" | grep -q 'NEEDED.*librainbow-workspace.so.1' \
    || fail 'sessions plugin does not use librainbow-workspace.so.1'
# The application-management API is exported by the installed library under the Rainbow namespace.
nm -D --defined-only /usr/lib/librainbow-workspace.so.1.0.0 | grep -E 'RainbowWorkSpace.*resolveApplicationIdentity' >/dev/null \
    || fail 'librainbow-workspace does not export RainbowWorkSpace::resolveApplicationIdentity'

# --- CMake imported targets, and a tiny link through Rainbow::Workspace ---------------------
apk add cmake samurai build-base >/dev/null
t=$work/consumer
mkdir -p "$t/src" "$t/build"
cat > "$t/src/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(rainbow-workspace-consumer CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC OFF)
find_package(RainbowWorkspace 1 CONFIG REQUIRED)
find_package(RainbowTaskManager 1 CONFIG REQUIRED)
foreach(t Rainbow::Workspace Rainbow::TaskManager)
    if(NOT TARGET ${t})
        message(FATAL_ERROR "imported target ${t} not found")
    endif()
endforeach()
get_target_property(ws_inc Rainbow::Workspace INTERFACE_INCLUDE_DIRECTORIES)
get_target_property(tm_inc Rainbow::TaskManager INTERFACE_INCLUDE_DIRECTORIES)
if(NOT "${ws_inc}" MATCHES "/usr/include/rainbow-workspace")
    message(FATAL_ERROR "Rainbow::Workspace include dirs: ${ws_inc}")
endif()
if(NOT "${tm_inc}" MATCHES "/usr/include/rainbow-taskmanager")
    message(FATAL_ERROR "Rainbow::TaskManager include dirs: ${tm_inc}")
endif()
message(STATUS "RainbowWorkspace ${RainbowWorkspace_VERSION} at ${RainbowWorkspace_DIR}")
message(STATUS "RainbowTaskManager ${RainbowTaskManager_VERSION} at ${RainbowTaskManager_DIR}")
add_executable(resolve resolve.cpp)
target_link_libraries(resolve PRIVATE Rainbow::Workspace)
EOF
cat > "$t/src/resolve.cpp" <<'EOF'
#include <QCoreApplication>
#include <QTextStream>
#include <applicationmanagement.h>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    // Source spelling is KDE's; the target's compile definitions give it the Rainbow name.
    const KWorkSpace::ApplicationIdentity identity = KWorkSpace::resolveApplicationIdentity(QStringLiteral("onii-no-such-application.desktop"));
    QTextStream(stdout) << "valid=" << (identity.isValid() ? 1 : 0) << Qt::endl;
    return identity.isValid() ? 1 : 0;
}
EOF
cmake -S "$t/src" -B "$t/build" -G Ninja 2>&1 | tee "$work/consumer-configure.log"
grep -E 'RainbowWorkspace 1\.0\.0 at /usr/lib/cmake/RainbowWorkspace' "$work/consumer-configure.log" >/dev/null || fail 'RainbowWorkspace package was not found under /usr/lib/cmake'
grep -E 'RainbowTaskManager 1\.0\.0 at /usr/lib/cmake/RainbowTaskManager' "$work/consumer-configure.log" >/dev/null || fail 'RainbowTaskManager package was not found under /usr/lib/cmake'
cmake --build "$t/build"
readelf -d "$t/build/resolve" | grep -q 'NEEDED.*librainbow-workspace.so.1' || fail 'consumer does not link librainbow-workspace.so.1'
nm -D --undefined-only "$t/build/resolve" | grep -E 'RainbowWorkSpace.*resolveApplicationIdentity' >/dev/null \
    || fail 'consumer does not reference RainbowWorkSpace::resolveApplicationIdentity'
if nm -D --undefined-only "$t/build/resolve" | grep -E 'KWorkSpace'; then fail 'consumer references the stock KWorkSpace name'; fi
mkdir -p "$work/home" "$work/run"
chmod 700 "$work/run"
HOME=$work/home XDG_RUNTIME_DIR=$work/run QT_QPA_PLATFORM=offscreen timeout 60 "$t/build/resolve" | tee "$work/resolve.out"
grep -qx 'valid=0' "$work/resolve.out" || fail 'tiny consumer did not return an invalid identity for a missing application'
note 'cmake: Rainbow::Workspace and Rainbow::TaskManager imported; consumer linked and ran resolveApplicationIdentity'

# Exercise the exact installed ABI, native KService metadata, old standalone help rejection and
# profile-qualified dispatch with a disposable executable fixture. Actual ATL package compatibility
# is qualified separately against its installed native standalone executable.
apk add bash dbus >/dev/null
bash /in/packaging/fedora45/check-atl-app-info.sh standalone-fixture /usr
note 'native standalone App Info: exact personal/work identity, old handler absence, qualified argv'

# --- Receipt ---------------------------------------------------------------------------------
apk info -v | sort > /out/qualification-installed-packages.txt
note "qualification_installed_packages_sha256=$(sha256sum /out/qualification-installed-packages.txt | cut -d' ' -f1)"
for f in "$repo/$arch"/*.apk; do note "apk $(sha256sum "$f" | cut -d' ' -f1) $(basename "$f")"; done
note 'PASS'
