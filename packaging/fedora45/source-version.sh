#!/usr/bin/env bash
# One maintained source revision declares one Plasma ABI/toolchain target.
set -euo pipefail
checkout=${1:?Source checkout required}
revision=${2:?Exact source commit required}
[[ $revision =~ ^[0-9a-f]{40}$ ]]
test "$(git -C "$checkout" rev-parse "$revision^{commit}")" = "$revision"
version=$(git -C "$checkout" show "$revision:CMakeLists.txt" |
    sed -nE 's/^set\(PROJECT_VERSION "([0-9]+\.[0-9]+\.[0-9]+)"\)$/\1/p')
case $version in
    6.8.3) printf '%s\t%s\t%s\n' "$version" release LAVENDER_QT_SERIES ;;
    6.8.4) printf '%s\t%s\t%s\n' "$version" updates LAVENDER_DESKTOP_QT_SERIES ;;
    *) printf 'Unsupported or ambiguous source PROJECT_VERSION: %s\n' "$version" >&2; exit 1 ;;
esac
