#!/usr/bin/env bash
# Resolve the selected maintained source to one immutable commit and archive exactly that commit.
# Runs on the CI host. Reads Git objects only: a dirty checkout or build artifacts cannot enter.
#   ci-source.sh CHECKOUT SOURCE_REF WORKFLOW_SHA OUTDIR
set -euo pipefail

checkout=${1:?Maintained source checkout required}
ref=${2:?Source SHA, branch or tag required}
workflow_sha=${3:?Workflow commit required}
out=${4:?Output directory required}
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
apkbuild_pkgver=$(sed -nE 's/^pkgver=([0-9.]+)$/\1/p' "$here/APKBUILD")

sha=$(git -C "$checkout" rev-parse --verify --end-of-options "$ref^{commit}")
[[ $sha =~ ^[0-9a-f]{40}$ && $workflow_sha =~ ^[0-9a-f]{40}$ ]]

show() { git -C "$checkout" show "$sha:$1"; }

version=$(show CMakeLists.txt | sed -nE 's/^set\(PROJECT_VERSION "([0-9]+\.[0-9]+\.[0-9]+)"\)$/\1/p')
qt_min=$(show CMakeLists.txt | sed -nE 's/^set\(QT_MIN_VERSION "([0-9.]+)"\)$/\1/p')
kf_min=$(show CMakeLists.txt | sed -nE 's/^set\(KF6_MIN_VERSION "([0-9.]+)"\)$/\1/p')
if [[ -z $version || -z $qt_min || -z $kf_min ]]; then
    echo 'Selected source does not declare PROJECT_VERSION, QT_MIN_VERSION and KF6_MIN_VERSION' >&2
    exit 1
fi
if [[ $version != "$apkbuild_pkgver" ]]; then
    printf 'Source declares %s but the APKBUILD packages %s\n' "$version" "$apkbuild_pkgver" >&2
    exit 1
fi
# The build needs these exact targets and install subdirectories in the selected source.
for f in libkworkspace/CMakeLists.txt libtaskmanager/CMakeLists.txt components/sessionsprivate/CMakeLists.txt \
    libkworkspace/applicationmanagement.h LICENSES/LGPL-2.0-or-later.txt; do
    git -C "$checkout" cat-file -e "$sha:$f" || { printf 'Selected source lacks %s\n' "$f" >&2; exit 1; }
done

mkdir -p "$out"
out=$(cd "$out" && pwd)
tarball=$out/onii-rainbow-workspace-$version.tar.gz
git -C "$checkout" archive --format=tar.gz --prefix="onii-rainbow-workspace-$version/" "$sha" -o "$tarball"

# The archive must hold every tracked file and nothing else (export-ignore would hide files).
git -C "$checkout" ls-tree -r --name-only "$sha" | grep -v '^$' | sort > "$out/.tracked"
tar -tzf "$tarball" | sed -e "s|^onii-rainbow-workspace-$version/||" -e '/\/$/d' -e '/^$/d' -e '/^pax_global_header$/d' | sort > "$out/.archived"
if ! diff -q "$out/.tracked" "$out/.archived" >/dev/null; then
    echo 'Archive does not match the tracked files of the selected commit:' >&2
    diff "$out/.tracked" "$out/.archived" | head -40 >&2
    exit 1
fi
rm -f "$out/.tracked" "$out/.archived"
tar -xOzf "$tarball" "onii-rainbow-workspace-$version/CMakeLists.txt" | cmp - <(show CMakeLists.txt)

cat > "$out/source.env" <<EOF
SOURCE_SHA=$sha
WORKFLOW_SHA=$workflow_sha
PKGVER=$version
QT_MIN_VERSION=$qt_min
KF6_MIN_VERSION=$kf_min
TARBALL=$(basename "$tarball")
TARBALL_SHA256=$(sha256sum "$tarball" | cut -d' ' -f1)
EOF
printf '%s\n' "$ref" > "$out/source-ref.txt"
cat "$out/source.env"
