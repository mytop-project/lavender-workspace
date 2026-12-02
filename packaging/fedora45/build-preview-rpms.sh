#!/usr/bin/env bash
set -euo pipefail

if [[ ${GITHUB_ACTIONS:-} != true ]] ||
    [[ ${GITHUB_REF:-} != refs/heads/unstable && ${GITHUB_REF:-} != refs/heads/review/* ]] ||
    [[ $(rpm -E '%fedora') != 45 || $(uname -m) != x86_64 ]]; then
    printf '%s\n' 'Plasma preview builds run only on Unstable or a review branch in the Fedora 45 x86_64 workflow.' >&2
    exit 1
fi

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
    local name=$1 release=$2 sha256=$3 checkout=$4 version=6.8.4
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

stage_package plasma-workspace 1.fc45 \
    0aebe770d1668a44189220ffff3026b82a91e5e9b281ca8986a739ccffbc7201 "$workspace_checkout"
build_package plasma-workspace
createrepo_c "$repository"

# Resolve the Mobile build against the patched Workspace headers and libraries.
dnf5 -y "${repo_options[@]}" install "$repository"/plasma-workspace-devel-6.8.4-1.mytop.1.fc45.*.rpm
stage_package plasma-mobile 1.fc45 \
    49b87a9140cdc5457b33f1455422d121636a0968b0fbbf403199a038e16dcad1 "$mobile_checkout"
build_package plasma-mobile
createrepo_c --update "$repository"

dnf5 -y --refresh "${repo_options[@]}" install \
    "$repository"/plasma-workspace-6.8.4-1.mytop.1.fc45.*.rpm \
    "$repository"/plasma-mobile-6.8.4-1.mytop.1.fc45.*.rpm
test -x /usr/bin/plasmashell
test -r /usr/bin/plasmashell.mytop-adapters-v1
test -d /usr/share/plasma/shells/org.kde.plasma.mobileshell
rpm -q plasma-workspace plasma-mobile libkworkspace6

printf 'plasma-workspace %s\nplasma-mobile %s\n' \
    "$WORKSPACE_PACKAGING_REV" "$MOBILE_PACKAGING_REV" > "$repository/source-revisions.txt"
