# SPDX-License-Identifier: Apache-2.0
"""Private per-user configuration for Phone Edge."""

import json
import os
from pathlib import Path
import re
from tempfile import NamedTemporaryFile

CONFIG_DIR = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "phone-edge"
RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "phone-edge"
SETTINGS = CONFIG_DIR / "settings.json"
LAYOUT = CONFIG_DIR / "layout.conf"
PORT = 24801
DESKTOP = "phone-edge-desktop"
PHONE = "phone-edge-phone"
UNIT = "phone-edge.service"


def bluetooth_address(value):
    if not isinstance(value, str) or not re.fullmatch(r"(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}", value):
        raise ValueError("Expected a Bluetooth address in XX:XX:XX:XX:XX:XX format.")
    return value.upper()


def load():
    """Read and validate setup data before starting a service."""
    data = json.loads(SETTINGS.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError("Invalid Phone Edge settings.")
    data["phone_address"] = bluetooth_address(data.get("phone_address"))
    adapter = data.get("adapter_address")
    data["adapter_address"] = bluetooth_address(adapter) if adapter is not None else None
    for name, limit in (("width", 32767), ("height", 32767), ("port", 65535)):
        value = data.get(name)
        if type(value) is not int or not 1 <= value <= limit:
            raise ValueError(f"Invalid {name} in settings.json.")
    device_id = data.get("kde_device_id")
    if device_id is not None and (
        not isinstance(device_id, str) or not re.fullmatch(r"[a-zA-Z0-9_]{1,128}", device_id)
    ):
        raise ValueError("Invalid KDE Connect device ID.")
    binary = data.get("deskflow_core")
    if not isinstance(binary, str) or not Path(binary).is_absolute():
        raise ValueError("Expected an absolute path to the patched deskflow-core.")
    return data


def write_private(path, value):
    """Replace a config file atomically, with owner-only permissions."""
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent, delete=False) as staged:
        tmp = Path(staged.name)
        try:
            staged.write(value)
            staged.close()
            tmp.replace(path)
        finally:
            tmp.unlink(missing_ok=True)


def layout_text(side):
    opposite = {"left": "right", "right": "left"}[side]
    return (
        f"section: links\n    {DESKTOP}:\n        {side} = {PHONE}\n"
        f"    {PHONE}:\n        {opposite} = {DESKTOP}\nend\n\nsection: options\nend\n"
    )


def current_side():
    try:
        text = LAYOUT.read_text(encoding="utf-8")
    except FileNotFoundError:
        return "unknown"
    for side in ("left", "right"):
        if text == layout_text(side):
            return side
    return "unknown"
