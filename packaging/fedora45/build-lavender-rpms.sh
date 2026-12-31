#!/usr/bin/env bash
# Build the parallel Lavender workspace RPMs on GitHub Actions only,
# then prove they overlap nothing in the stock Plasma packages.
set -euo pipefail

if [[ ${GITHUB_ACTIONS:-} != true ]] ||
    [[ ${GITHUB_REF:-} != refs/heads/unstable &&
       ( ${GITHUB_EVENT_NAME:-} != workflow_dispatch || ${GITHUB_REF:-} != refs/heads/* ||
         ${GITHUB_REF:-} == refs/heads/main || ${GITHUB_REF:-} == refs/heads/review/* ) ]] ||
    [[ $(rpm -E '%fedora') != 45 || $(uname -m) != x86_64 ]]; then
    printf '%s\n' 'Lavender workspace builds run on unstable or a manually selected maintained source branch in the Fedora 45 x86_64 workflow.' >&2
    exit 1
fi

checkout=${1:?Maintained source checkout required}
repository=${2:?Repository output directory required}
revision=${PACKAGING_REV:?Exact workflow source commit required}
test "$(git -C "$checkout" rev-parse HEAD)" = "$revision"
packaging=$checkout/packaging/fedora45
IFS=$'\t' read -r version expected_repos qt_series_var < <(bash "$packaging/source-version.sh" "$checkout" "$revision")
test "$version" = "${UPSTREAM_VERSION:?Selected source version required}"
test "$expected_repos" = "${FEDORA_REPOS:?Selected Fedora repositories required}"
# Stock RPMs are dependency metadata and overlap evidence only, never product sources.
case $version in
    6.8.3) release=1.fc45; sha256=6955448abcf4bc28e818bacdf1339e9ecc427920fe1bf55e148d55c8c77eb1e1 ;;
    6.8.4) release=1.fc45; sha256=0aebe770d1668a44189220ffff3026b82a91e5e9b281ca8986a739ccffbc7201 ;;
    *) printf 'Unsupported Plasma release %s\n' "$version" >&2; exit 1 ;;
esac

work=$(mktemp -d "${RUNNER_TEMP:?}/lavender-rpm.XXXXXX")
trap 'rm -rf "$work"' EXIT
top=$work/top
mkdir -p "$top/SPECS" "$top/SOURCES" "$repository"
koji=https://kojipkgs.fedoraproject.org/packages/plasma-workspace/$version/$release
curl --fail --silent --show-error --location --retry 3 \
    "$koji/src/plasma-workspace-$version-$release.src.rpm" -o "$work/stock.src.rpm"
printf '%s  %s\n' "$sha256" "$work/stock.src.rpm" | sha256sum --check
# Extract only the stock spec's dependency declarations. The stock tarball is
# not extracted, staged, or built.
rpm2cpio "$work/stock.src.rpm" | cpio -i --to-stdout '*/plasma-workspace.spec' 'plasma-workspace.spec' > "$work/stock.spec"
test -s "$work/stock.spec"
source_archive="$top/SOURCES/lavender-workspace-$version.tar.xz"
# Commit-bound archive excludes every untracked build artifact and dirty working file.
git -C "$checkout" archive --format=tar --prefix="lavender-workspace-$version/" "$revision" | xz -T1 -6 > "$source_archive"
source_sha=$(sha256sum "$source_archive" | cut -d' ' -f1)
# Prove that the archive contains the declared maintained source, not stock files.
tar -xOf "$source_archive" "lavender-workspace-$version/CMakeLists.txt" > "$work/archive-CMakeLists.txt"
git -C "$checkout" show "$revision:CMakeLists.txt" | cmp - "$work/archive-CMakeLists.txt"
git -C "$checkout" show "$revision:packaging/fedora45/lavender-extras/lavender-screensaver-bridge" > "$top/SOURCES/lavender-screensaver-bridge"
# The Fedora spec is the single source of the build dependencies.
grep -E '^BuildRequires:' "$work/stock.spec" > "$top/SOURCES/fedora-buildrequires.inc"
# Inline the dependency list so `dnf builddep --spec` needs no rpmbuild directories.
sed -e "s/^Version:        .*/Version:        $version/" \
    -e "/^%include .*fedora-buildrequires.inc/{r $top/SOURCES/fedora-buildrequires.inc" -e d -e '}' \
    <(git -C "$checkout" show "$revision:packaging/fedora45/lavender-workspace.spec") > "$top/SPECS/lavender-workspace.spec"
grep -c '^BuildRequires:' "$top/SPECS/lavender-workspace.spec"
if grep -q '^%include' "$top/SPECS/lavender-workspace.spec"; then echo 'unresolved %include' >&2; exit 1; fi

dnf5 -y install kf6-rpm-macros systemd-rpm-macros cmake gcc-c++ ninja-build
dnf5 -y builddep --spec "$top/SPECS/lavender-workspace.spec"
rpmbuild -bb --define "_topdir $top" --define "lavender_workspace_url https://github.com/${GITHUB_REPOSITORY:?}/tree/$revision" --define "lavender_build ${GITHUB_RUN_NUMBER:-1}.${GITHUB_RUN_ATTEMPT:-1}" \
    "$top/SPECS/lavender-workspace.spec"
cp "$top"/RPMS/*/lavender-*.rpm "$repository/"
createrepo_c "$repository"
ls -l "$repository"

# --- Overlap proof against the stock Fedora packages of the same release ---
stock=$work/stock
mkdir "$stock"
for pkg in plasma-workspace plasma-workspace-common plasma-workspace-libs plasma-workspace-devel \
    plasma-workspace-doc libkworkspace6 plasma-lookandfeel-fedora sddm-wayland-plasma; do
    arch=x86_64
    case $pkg in plasma-workspace-doc|plasma-lookandfeel-fedora|sddm-wayland-plasma) arch=noarch ;; esac
    curl --fail --silent --show-error --location --retry 3 \
        "$koji/$arch/$pkg-$version-$release.$arch.rpm" -o "$stock/$pkg.rpm"
done
fail=0
{ for r in "$stock"/*.rpm; do rpm -qpl "$r"; done; } | sort -u > "$work/stock-files"
{ for r in "$repository"/*.rpm; do rpm -qpl "$r"; done; } | sort -u > "$work/lavender-files"
if comm -12 "$work/stock-files" "$work/lavender-files" | grep .; then
    echo 'FAIL: Lavender RPMs share paths with stock Plasma.' >&2; fail=1
fi
test $fail = 1 || echo "file overlap with stock $version: none"
{ for r in "$stock"/*.rpm; do rpm -qp --provides "$r" | sed 's/ .*//'; done; } | sort -u > "$work/stock-provides"
{ for r in "$repository"/*.rpm; do rpm -qp --provides "$r" | sed 's/ .*//'; done; } | sort -u > "$work/lavender-provides"
echo 'Lavender provides:'; cat "$work/lavender-provides"
if comm -12 "$work/stock-provides" "$work/lavender-provides" | grep .; then
    echo 'FAIL: Lavender RPMs provide capabilities that stock Plasma provides.' >&2; fail=1
fi
for r in "$repository"/*.rpm; do
    for tag in conflicts obsoletes; do
        out=$(rpm -qp --$tag "$r" | grep -v '^$' || :)
        if [[ -n $out ]]; then printf 'FAIL: %s declares %s: %s\n' "${r##*/}" "$tag" "$out" >&2; fail=1; fi
    done
done
# Every file sits under the private prefix (plus package-named license files).
if rpm -qpl "$repository"/*.rpm | grep -v '^/usr/lib/lavender' | grep -v '^/usr/share/licenses/lavender-' | grep .; then
    echo 'FAIL: files outside /usr/lib/lavender.' >&2; fail=1
fi
test $fail = 0

# --- No shared names with KDE (tracker #1013): sonames, QML modules, CMake packages,
# Plasma plugin and package ids, exported C++ symbols. plasma-desktop (any release; its names
# do not change between releases) is added so its applets and shell package are compared too.
names_stock=$work/names-stock
mkdir "$names_stock"
cp "$stock"/*.rpm "$names_stock/"
dnf5 -y --enablerepo=updates download --destdir "$names_stock" --arch x86_64 --arch noarch \
    plasma-desktop >/dev/null
bash "${KDE_NAME_GUARD:?KDE_NAME_GUARD (carabiner packaging/check-kde-name-overlap.sh) required}" "$repository" "$names_stock"

# --- Install beside stock when the Fedora repositories still carry this release ---
if dnf5 -y install "plasma-workspace-$version" "plasma-desktop-$version" "libplasma-$version" >/dev/null 2>&1; then
    rpm -q plasma-workspace plasma-desktop libplasma
    rpm -qa --qf '%{NAME}\n' | grep -E '^(plasma-workspace|plasma-workspace-common|plasma-workspace-libs|libkworkspace6|plasma-desktop|libplasma)$' | sort > "$work/stock-names"
    rpm -Va $(cat "$work/stock-names") > "$work/verify-before" || :
    dnf5 -y --repofrompath="lavender-local,file://$repository" --setopt=lavender-local.gpgcheck=0 \
        install lavender-workspace
    rpm -Va $(cat "$work/stock-names") > "$work/verify-after" || :
    diff "$work/verify-before" "$work/verify-after"
    rpm -qf /usr/bin/plasmashell | grep -q '^plasma-workspace-'
    rpm -qf /usr/lib/lavender/bin/plasmashell | grep -q '^lavender-shell-'
    echo "stock plasmashell resolves to: $(rpm -qf /usr/bin/plasmashell)"
    # No LD_LIBRARY_PATH: RUNPATH alone must find the Rainbow libraries, and nothing may load
    # KDE's libkworkspace6 or libtaskmanager under the Lavender prefix (tracker #1013).
    echo "Lavender's plasmashell links:"
    ldd /usr/lib/lavender/bin/plasmashell | grep -E 'rainbow|kworkspace|taskmanager' || :
    ldd /usr/lib/lavender/bin/plasmashell | grep -q '/usr/lib/lavender/lib64/librainbow-workspace.so.1' ||
        { echo 'FAIL: plasmashell does not find librainbow-workspace through RUNPATH'; exit 1; }
    for f in $(find /usr/lib/lavender -name '*.so*' -type f) /usr/lib/lavender/bin/plasmashell; do
        if ldd "$f" | grep -q 'not found'; then echo "FAIL: unresolved libraries in $f"; ldd "$f" | grep 'not found'; exit 1; fi
        if ldd "$f" | grep -E '/usr/lib/lavender/.*(libkworkspace6|libtaskmanager)'; then echo "FAIL: $f"; exit 1; fi
    done
    echo 'install beside stock: ok'
else
    echo "Fedora repositories no longer carry stock Plasma $version; install check skipped (file and provides overlap checked above)."
fi
printf 'source-version %s\nlavender-workspace-source %s\nsource-archive-sha256 %s\nfedora-repositories %s\nqt-lockstep-variable %s\n' \
    "$version" "$revision" "$source_sha" "$expected_repos" "$qt_series_var" > "$repository/source-revisions.txt"
# Provenance in the log and the run summary, so a pin can be written without downloading the artifact.
cat "$repository/source-revisions.txt"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    { echo '```'; cat "$repository/source-revisions.txt"; echo '```'; } >> "$GITHUB_STEP_SUMMARY"
fi
for rpm in "$repository"/*.rpm; do
    test "$(rpm -qp --qf '%{URL}' "$rpm")" = "https://github.com/$GITHUB_REPOSITORY/tree/$revision"
done
