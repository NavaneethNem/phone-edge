# Omarchy integration

Phone Hub is an optional Omarchy bar widget for Phone Edge. It shows the Bluetooth sharing state, switches the phone edge, and controls the configured KDE Connect device. The widget updates its status while the panel is open.

## Phone Hub

Install and configure Phone Edge using `./install.sh --omarchy`. Then validate the plugin and add it to your bar.

```sh
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
omarchy plugin validate "$config_dir/omarchy/plugins/phone-edge.hub"
omarchy bar put phone-edge.hub --section right
```

To open Phone Hub with **Super+Alt+P**, add this to your Hyprland `bindings.lua`. Pick an unused shortcut if that combination already has a binding.

```lua
o.bind("SUPER + ALT + P", "Phone Hub", { panel = "phone-edge.hub" },
  { allow_input_capture = true })
```

KDE Connect notifications and clipboard sharing need the optional KDE Connect pairing and device selection in Phone Edge. The Bluetooth toggle works independently.

## Touchpad swipes

Add `require("hypr.phone-edge-gestures")` to `input.lua` after installing with `--omarchy`.

The integration takes over Omarchy's standard three-finger swipe bindings. On the phone, swiping up opens Recents on supported Android keyboards and horizontal swipes switch apps. Longer horizontal swipes advance farther through the app list. On the desktop, horizontal swipes switch workspaces, a down swipe opens the Omarchy menu, and an up swipe has no action.

After changing the Hyprland configuration, reload it and check for errors.

```sh
hyprctl reload
hyprctl configerrors
```
