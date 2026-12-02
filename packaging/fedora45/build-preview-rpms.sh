#!/usr/bin/env bash
set -euo pipefail

if [[ ${GITHUB_ACTIONS:-} != true ]] ||
    [[ ${GITHUB_REF:-} != refs/heads/unstable && ${GITHUB_REF:-} != refs/heads/review/* ]] ||
    [[ $(rpm -E '%fedora') != 45 || $(uname -m) != x86_64 ]]; then
    printf '%s\n' 'Plasma preview builds run only on Unstable or a review branch in the Fedora 45 x86_64 workflow.' >&2
    exit 1
fi

version=${PLASMA_VERSION:?PLASMA_VERSION required}
# Source RPM release and SHA-256 for each supported Fedora 45 Plasma release.
case $version in
    6.8.3)
        workspace_release=1.fc45
        workspace_sha256=6955448abcf4bc28e818bacdf1339e9ecc427920fe1bf55e148d55c8c77eb1e1
        mobile_release=1.fc45
        mobile_sha256=5efe51185fc350536da6b46cad40255cecb5d981cc96c73f714e6ab1c6abe0e1
        ;;
    6.8.4)
        workspace_release=1.fc45
        workspace_sha256=0aebe770d1668a44189220ffff3026b82a91e5e9b281ca8986a739ccffbc7201
        mobile_release=1.fc45
        mobile_sha256=49b87a9140cdc5457b33f1455422d121636a0968b0fbbf403199a038e16dcad1
        ;;
    *) printf 'Unsupported Plasma release %s\n' "$version" >&2; exit 1 ;;
esac

workspace_checkout=${1:?Workspace packaging checkout required}
mobile_checkout=${2:?Mobile packaging checkout required}
repository=${3:?Repository output directory required}
test "$(git -C "$workspace_checkout" rev-parse HEAD)" = "${WORKSPACE_PACKAGING_REV:?}"
test "$(git -C "$mobile_checkout" rev-parse HEAD)" = "${MOBILE_PACKAGING_REV:?}"

build_root=$(mktemp -d "${RUNNER_TEMP:?}/mytop-plasma-rpm.XXXXXX")
trap 'rm -rf "$build_root"' EXIT
mkdir "$repository"
repo_options=(
    --repofrompath="mytop-plasma-local,file://$repository"
    --setopt=mytop-plasma-local.gpgcheck=0
    --setopt=localpkg_gpgcheck=0
)

stage_package() {
    local name=$1 release=$2 sha256=$3 checkout=$4
    local top="$build_root/$name" archive="$build_root/$name.src.rpm"
    local patches="$checkout/packaging/fedora45"
    mkdir -p "$top/SPECS" "$top/SOURCES"
    curl --fail --silent --show-error --location --retry 3 \
        "https://kojipkgs.fedoraproject.org/packages/$name/$version/$release/src/$name-$version-$release.src.rpm" \
        -o "$archive"
    printf '%s  %s\n' "$sha256" "$archive" | sha256sum --check
    (cd "$top/SOURCES" && rpm2cpio "$archive" | cpio -id --no-absolute-filenames)
    mv "$top/SOURCES/$name.spec" "$top/SPECS/"
    (cd "$top/SPECS" && patch --batch --fuzz=0 -p1 < "$patches/$name-$version.spec.patch")
    cp "$patches/$name-6.8.1-mytop.patch" "$top/SOURCES/"
}

build_package() {
    local name=$1
    local top="$build_root/$name"
    dnf5 -y builddep --spec "$top/SPECS/$name.spec"
    rpmbuild -bb --define "_topdir $top" "$top/SPECS/$name.spec"
    for package in "$top"/RPMS/*/*.rpm; do
        case ${package##*/} in
            *-debuginfo-*|*-debugsource-*) continue ;;
        esac
        cp "$package" "$repository/"
    done
}

stage_package plasma-workspace "$workspace_release" \
    "$workspace_sha256" "$workspace_checkout"
build_package plasma-workspace
createrepo_c "$repository"

# Resolve the Mobile build against the patched Workspace headers and libraries.
dnf5 -y "${repo_options[@]}" install "$repository"/plasma-workspace-devel-$version-1.mytop.1.fc45.*.rpm
stage_package plasma-mobile "$mobile_release" \
    "$mobile_sha256" "$mobile_checkout"
build_package plasma-mobile
createrepo_c --update "$repository"

dnf5 -y --refresh "${repo_options[@]}" install \
    "$repository"/plasma-workspace-$version-1.mytop.1.fc45.*.rpm \
    "$repository"/plasma-mobile-$version-1.mytop.1.fc45.*.rpm
test -x /usr/bin/plasmashell
test -r /usr/bin/plasmashell.mytop-adapters-v1
test -d /usr/share/plasma/shells/org.kde.plasma.mobileshell
rpm -q plasma-workspace plasma-mobile libkworkspace6

printf 'plasma %s\nplasma-workspace %s\nplasma-mobile %s\n' \
    "$version" "$WORKSPACE_PACKAGING_REV" "$MOBILE_PACKAGING_REV" > "$repository/source-revisions.txt"
