# Phone Edge

Move the pointer past your Linux desktop's edge to use your keyboard and
mouse on a nearby Android phone. The phone uses its own display and sees
the computer as a Bluetooth Classic keyboard and mouse.

**Tested hardware:** Galaxy S25 on Omarchy with Hyprland 0.57.2 and BlueZ.
This is an early Linux release. Other phones, Bluetooth adapters, and
Wayland compositors need compatibility testing.

## Install

You need BlueZ, a graphical systemd user session, and a Wayland compositor
with a working InputCapture portal and libei. The Bluetooth connection uses
Android's built-in keyboard and mouse support. You can keep Developer
options off for input sharing.

Install the build and runtime dependencies. On Arch Linux:

```sh
sudo pacman -S --needed base-devel cmake curl qt6-base qt6-tools openssl \
  glib2 libportal libei libxkbcommon libusb systemd bluez iproute2 \
  python python-dbus python-gobject
```

Build the pinned Deskflow server and install Phone Edge for your user:

```sh
./scripts/build-deskflow.sh
./install.sh
```

The [Deskflow build instructions](patches/README.md) cover other toolchains.
Use `./install.sh --omarchy` for the optional widget and swipe integration,
then follow the [Omarchy instructions](omarchy/README.md) to activate them.

## Set up a phone

1. Enable Bluetooth on the phone and laptop and pair them in Bluetooth settings.
2. Get the phone address with `~/.local/bin/phone-edge devices`. The command
   also lists the laptop adapter for each paired device.
3. Configure the phone's address and portrait screen dimensions. The address
   and dimensions below are examples.

   ```sh
   ~/.local/bin/phone-edge setup \
     --phone 02:00:00:00:00:01 --size 1080x2400 \
     --deskflow-core "$PWD/build/deskflow-core" --side right
   ~/.local/bin/phone-edge start
   ```

4. When `~/.local/bin/phone-edge status` shows `"sharing": "connected"`, move
   the pointer past the selected desktop edge. Run `phone-edge stop` to end
   sharing. Use `side-left` or `side-right` to change the edge.

Setup accepts `--adapter` for a phone paired on multiple adapters and
`--port` if the default loopback port 24801 is occupied. Stop sharing before
running setup again. The service waits if the configured phone is out of
range. After a Bluetooth bond error, remove the pairing on both devices and
pair again. Connection details are in
`journalctl --user -u phone-edge.service -u phone-edge-hid.service`.

If the keyboard falls silent while the pointer still moves on Hyprland,
[modifier capture](https://github.com/hyprwm/Hyprland/discussions/16935)
can prevent a known keyboard reset. For Lua configurations, add
`hl.config({ input_capture = { capture_modifiers = true } })` to your input
settings, then reload Hyprland.

## Clipboard and notifications

Install KDE Connect on the phone and laptop, then pair them in KDE Connect.
Pass `--kde-device ID` to setup using the ID from `kdeconnect-cli --list-devices`.
Phone Hub can then toggle clipboard sync and incoming notifications for that
peer. Android notification access must be granted on the phone.

For phone-to-laptop clipboard, Android supports the KDE Connect **Send
clipboard** tile. Automatic sending depends on the
[KDE Connect Android permissions workaround](https://userbase.kde.org/KDEConnect#Log_Reading).
Phone Edge leaves those phone permissions to the user.

## Development and licenses

`make check` builds the C client and runs the Bluetooth target-selection tests.
The Bluetooth services and certificates are generated or installed per user.
TLS binds to loopback and both ends verify their peer's certificate fingerprint.

The Phone Edge code and vendored [Deskflow Bridge](https://github.com/gh6497/deskflow-bridge)
client are licensed under [Apache 2.0](LICENSE). The
[Deskflow server patch and its build recipe](patches/README.md) use Deskflow's
pinned upstream source. The patch is GPL-2.0-only with Deskflow's OpenSSL
exception. This repository distributes source and the build recipe.
