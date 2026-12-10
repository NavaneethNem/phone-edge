#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
app_dir="$HOME/.local/lib/phone-edge"
bin_dir="$HOME/.local/bin"
config_home=${XDG_CONFIG_HOME:-$HOME/.config}

case "${1:-}" in
    "") install_omarchy=false ;;
    --omarchy) install_omarchy=true ;;
    *)
        printf 'Usage: %s [--omarchy]\n' "$0" >&2
        exit 2
        ;;
esac
if (($# > 1)); then
    printf 'Usage: %s [--omarchy]\n' "$0" >&2
    exit 2
fi

command_link="$bin_dir/phone-edge"
if [[ -e "$command_link" || -L "$command_link" ]]; then
    if [[ "$(readlink -- "$command_link" || true)" != "$app_dir/phone-edge" ]]; then
        printf 'Cannot install over an existing command at %s\n' "$command_link" >&2
        exit 1
    fi
fi

cd -- "$source_dir"
make
install -d "$app_dir" "$bin_dir" "$config_home/systemd/user"
for file in phone-edge phone-edge-hid run-deskflow; do
    install -m 0755 "src/$file" "$app_dir/$file"
done
install -m 0644 src/phone_edge_config.py src/omarchy-hid.xml "$app_dir/"
install -m 0755 build/phone-edge-classic "$app_dir/phone-edge-classic"
install -m 0644 systemd/phone-edge.service systemd/phone-edge-hid.service "$config_home/systemd/user/"
ln -sfn "$app_dir/phone-edge" "$command_link"

if $install_omarchy; then
    plugin="$config_home/omarchy/plugins/phone-edge.hub"
    install -d "$plugin/i18n" "$config_home/hypr"
    install -m 0644 omarchy/phone-edge.hub/{manifest.json,BarWidget.qml} "$plugin/"
    install -m 0644 omarchy/phone-edge.hub/i18n/en.json "$plugin/i18n/"
    install -m 0644 omarchy/phone-edge-gestures.lua "$config_home/hypr/"
    install -m 0755 src/phone-edge-gesture "$app_dir/"
    printf 'See omarchy/README.md to activate Phone Hub and gestures.\n'
fi

systemctl --user daemon-reload
printf 'Installed %s. Pair your phone and run phone-edge setup.\n' "$bin_dir/phone-edge"
