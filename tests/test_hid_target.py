# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import runpy
import sys
from types import SimpleNamespace
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
with patch.dict(
    sys.modules, {"phone_edge_config": SimpleNamespace(RUNTIME_DIR=Path("/unused"), load=None)},
):
    find_target = runpy.run_path(str(ROOT / "src" / "phone-edge-hid"))["find_target"]

PHONE = "02:00:00:00:00:01"
FIRST = "02:00:00:00:00:02"
SECOND = "02:00:00:00:00:03"


def make_device(adapter, connected=False):
    return {
        "org.bluez.Device1": {
            "Address": PHONE,
            "AddressType": "public",
            "Adapter": adapter,
            "Paired": True,
            "Connected": connected,
        },
    }


class TargetSelectionTest(unittest.TestCase):
    def setUp(self):
        self.first = "/org/bluez/hci0/dev_02_00_00_00_00_01"
        self.second = "/org/bluez/hci1/dev_02_00_00_00_00_01"
        self.objects = {
            "/org/bluez/hci0": {"org.bluez.Adapter1": {"Address": FIRST, "Powered": True}},
            "/org/bluez/hci1": {"org.bluez.Adapter1": {"Address": SECOND, "Powered": True}},
            self.first: make_device("/org/bluez/hci0"),
            self.second: make_device("/org/bluez/hci1", connected=True),
        }

    def test_prefers_connected_phone_unless_adapter_is_selected(self):
        self.assertEqual(find_target(self.objects, PHONE, None), (self.second, SECOND))
        self.assertEqual(find_target(self.objects, PHONE, FIRST), (self.first, FIRST))

    def test_skips_unpowered_or_unbonded_classic_bearers(self):
        self.objects["/org/bluez/hci0"]["org.bluez.Adapter1"]["Powered"] = False
        self.objects[self.second]["org.bluez.Bearer.BREDR1"] = {"Paired": True, "Bonded": False}
        self.assertIsNone(find_target(self.objects, PHONE, None))

    def test_skips_a_phone_with_only_an_le_address_or_without_pairing(self):
        self.objects[self.first]["org.bluez.Device1"]["AddressType"] = "random"
        self.objects[self.second]["org.bluez.Device1"]["Paired"] = False
        self.assertIsNone(find_target(self.objects, PHONE, None))

    def test_requires_the_configured_phone(self):
        self.assertIsNone(find_target(self.objects, "02:00:00:00:00:04", None))


if __name__ == "__main__":
    unittest.main()
