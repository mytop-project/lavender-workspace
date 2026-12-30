#!/bin/sh
# Build the two Alpine packages in a fresh Alpine edge container, as root inside the container.
# Nothing is cached: the container, the signing key and the build tree are discarded afterwards.
#   /in   read-only: packaging/alpine-edge/ and source/ (from ci-source.sh)
#   /out  read-write: receives repo/<arch>/ and the build receipt
set -eu

. /in/packaging/alpine-edge/pins.env
. /in/source/source.env

arch=$(apk --print-arch)
: "${ONII_EXPECT_ARCH:?}"
[ "$arch" = "$ONII_EXPECT_ARCH" ] || { echo "running on $arch, expected $ONII_EXPECT_ARCH" >&2; exit 1; }
: "${ONII_PKGREL:?}"
case $ONII_PKGREL in *[!0-9]* | '') echo 'ONII_PKGREL must be a number' >&2; exit 1 ;; esac

# Use the native repositories of the exact official Alpine image, and record them.
cat /etc/apk/repositories

manifest=$(sed -e 's/#.*//' -e '/^plasma-workspace-dev$/d' /in/packaging/alpine-edge/makedepends.txt | tr -s ' \t\n' ' ')
if [ -z "${manifest# }" ]; then
    echo 'packaging/alpine-edge/makedepends.txt has no packages' >&2
    exit 1
fi

apk update
apk upgrade
apk add alpine-sdk

adduser -D builder
addgroup builder abuild
aports=/home/builder/aports/onii/onii-rainbow-workspace
install -d -o builder -g builder "$aports" /home/builder/packages
cp /in/packaging/alpine-edge/APKBUILD /in/packaging/alpine-edge/makedepends.txt "$aports/"
cp "/in/source/$TARBALL" "$aports/onii-rainbow-workspace-$PKGVER.tar.gz"
# No patches and exactly one source file.
if find "$aports" -name '*.patch' | grep .; then echo 'patches are not allowed' >&2; exit 1; fi
sed -i "s/^pkgrel=.*/pkgrel=$ONII_PKGREL/" "$aports/APKBUILD"
grep -qx "pkgver=$PKGVER" "$aports/APKBUILD"
grep -qx "source=\"\$pkgname-\$pkgver.tar.gz\"" "$aports/APKBUILD"
[ "$(sha256sum "$aports/onii-rainbow-workspace-$PKGVER.tar.gz" | cut -d' ' -f1)" = "$TARBALL_SHA256" ]
chown -R builder:builder /home/builder

# Disposable job key: generated here, trusted only in this container and the qualification
# container that receives the public half, never uploaded as a private key.
su builder -c 'abuild-keygen -a -n' >/dev/null
pub=$(find /home/builder/.config/abuild -maxdepth 1 -name '*.rsa.pub' -type f)
test -f "$pub"
cp "$pub" /etc/apk/keys/

# Native recipe validation/checksum first, before downloading the full desktop SDK.
su builder -c "cd $aports && abuild -d checksum"
# shellcheck disable=SC2086
apk add $manifest "plasma-workspace-dev=$ALPINE_PLASMA_WORKSPACE_VERSION"
su builder -c "cd $aports && export REPODEST=/home/builder/packages && abuild -d"

repo=/home/builder/packages/onii/$arch
ls -l "$repo"
count=$(ls "$repo"/*.apk | wc -l)
[ "$count" = 2 ] || { echo "expected exactly two .apk files, found $count" >&2; exit 1; }
ls "$repo/onii-rainbow-workspace-$PKGVER-r$ONII_PKGREL.apk" "$repo/onii-rainbow-workspace-dev-$PKGVER-r$ONII_PKGREL.apk"

mkdir -p "/out/repo/onii/$arch"
cp "$repo"/*.apk "$repo"/APKINDEX.tar.gz "/out/repo/onii/$arch/"
mkdir -p /out/signing-key
cp "$pub" /out/signing-key/

# Current build dependency receipt.
apk info -v | sort > /out/build-installed-packages.txt
ver() { grep -E "^$1-[0-9]" /out/build-installed-packages.txt | head -1 | sed "s/^$1-//"; }
{
    printf 'arch=%s\n' "$arch"
    printf 'image=%s\n' "${ONII_IMAGE_DIGEST:-unknown}"
    printf 'alpine_release=%s\n' "$(cat /etc/alpine-release)"
    printf 'source_sha=%s\n' "$SOURCE_SHA"
    printf 'source_requested_ref=%s\n' "$(cat /in/source/source-ref.txt)"
    printf 'workflow_sha=%s\n' "$WORKFLOW_SHA"
    printf 'source_version=%s\n' "$PKGVER"
    printf 'source_qt_min=%s\n' "$QT_MIN_VERSION"
    printf 'source_kf6_min=%s\n' "$KF6_MIN_VERSION"
    printf 'source_tarball_sha256=%s\n' "$TARBALL_SHA256"
    printf 'makedepends_sha256=%s\n' "$(sha256sum /in/packaging/alpine-edge/makedepends.txt | cut -d' ' -f1)"
    printf 'package_version=%s-r%s\n' "$PKGVER" "$ONII_PKGREL"
    printf 'build_qt6_qtbase=%s\n' "$(ver qt6-qtbase)"
    printf 'build_qt6_qtdeclarative=%s\n' "$(ver qt6-qtdeclarative)"
    printf 'build_kcoreaddons=%s\n' "$(ver kcoreaddons)"
    printf 'build_extra_cmake_modules=%s\n' "$(ver extra-cmake-modules)"
    printf 'job_key=%s\n' "$(basename "$pub")"
    for f in "$repo"/*.apk; do printf 'apk_sha256 %s %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "$(basename "$f")"; done
} > /out/build-receipt.txt
cat /out/build-receipt.txt
