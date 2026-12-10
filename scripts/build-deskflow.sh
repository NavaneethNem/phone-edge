#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
output="$root/build/deskflow-core"
jobs=4

usage() {
    printf '%s\n' "Usage: $0 [--output PATH] [--jobs N] [-- CMAKE_OPTIONS...]"
}

while (($#)); do
    case "$1" in
        --output)
            if (($# < 2)) || [[ -z "$2" || "$2" == -* ]]; then usage >&2; exit 2; fi
            output=$2
            shift 2
            ;;
        --jobs)
            if (($# < 2)) || [[ ! "$2" =~ ^[1-9][0-9]*$ ]]; then usage >&2; exit 2; fi
            jobs=$2
            shift 2
            ;;
        --help|-h) usage; exit 0 ;;
        --) shift; break ;;
        *) usage >&2; exit 2 ;;
    esac
done

for tool in cmake curl sha256sum tar patch; do
    command -v "$tool" >/dev/null || { printf 'Missing tool: %s\n' "$tool" >&2; exit 1; }
done

# Deskflow v1.27.0, pinned to its commit and archive content.
commit=081f6478e654a112168879e67a41ce7d7e4ae3af
sha256=d2a7b6686deda74095f5a8fe88826d4cdd5554f5e0a5362eec3e654098aa4191

mkdir -p -- "$root/build"
work=$(mktemp -d "$root/build/deskflow.XXXXXX")
staged_output=
cleanup() {
    rm -rf -- "$work"
    if [[ -n "$staged_output" ]]; then rm -f -- "$staged_output"; fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

archive="$work/deskflow.tar.gz"
curl --proto '=https' --proto-redir '=https' --fail --location --silent --show-error \
    --connect-timeout 15 --max-time 90 --retry 2 \
    --output "$archive" "https://codeload.github.com/deskflow/deskflow/tar.gz/$commit"
printf '%s  %s\n' "$sha256" "$archive" | sha256sum --check -

mkdir -- "$work/source"
tar -xzf "$archive" --strip-components=1 --no-same-owner -C "$work/source"
patch --batch --forward --fuzz=0 -p1 -d "$work/source" < "$root/patches/deskflow-relative-motion.patch"

cmake -S "$work/source" -B "$work/build" \
    -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTS=OFF \
    -DBUILD_INSTALLER=OFF -DBUILD_X11_SUPPORT=OFF "$@"
cmake --build "$work/build" --target deskflow-core --parallel "$jobs"

output_dir=$(dirname -- "$output")
mkdir -p -- "$output_dir"
staged_output=$(mktemp "$output_dir/.deskflow-core.XXXXXX")
install -m 0755 -- "$work/build/bin/deskflow-core" "$staged_output"
mv -fT -- "$staged_output" "$output"
staged_output=
printf 'Built %s\n' "$output"
