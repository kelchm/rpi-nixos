import contextlib
import io
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import aio


class Controls(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        for attr in ("DRIVER", "RTC"):
            p = patch.object(aio, attr, Path(tmp.name) / attr)
            p.start()
            self.addCleanup(p.stop)
        self.usb = aio.state_file("usb")
        self.usb.parent.mkdir(parents=True)
        self.usb.write_text("disabled\n")

    def run_cli(self, *args):
        out = io.StringIO()
        with patch("sys.argv", ["uconsole-aio", *args]), contextlib.redirect_stdout(out):
            aio.main()
        return out.getvalue()

    def test_status(self):
        self.assertEqual(json.loads(self.run_cli("--json")), {
            "power": {"usb": False, "sdr": None, "gps": None, "lora": None}, "rtc": None
        })
        self.assertIn("unavailable", self.run_cli("status"))
        rtc = aio.RTC / "rtc0"
        rtc.mkdir(parents=True)
        (rtc / "name").write_text("rpi-rtc soc:rtc\n")
        self.assertIsNone(aio.clock())
        (rtc / "name").write_text("rtc-pcf85063 10-0051\n")
        self.assertEqual(aio.clock(), "rtc0")

    def test_on_off_and_external_change(self):
        self.run_cli("on", "usb")
        self.assertEqual(self.usb.read_text(), "enabled\n")
        self.usb.write_text("disabled\n")
        self.run_cli("toggle", "usb")
        self.assertTrue(aio.power("usb"))
        self.run_cli("off", "usb")
        self.assertFalse(aio.power("usb"))

    def test_failed_write_and_missing_output(self):
        with patch.object(Path, "write_text", side_effect=PermissionError):
            with self.assertRaisesRegex(SystemExit, "Permission denied"):
                self.run_cli("off", "usb")
        with patch.object(Path, "write_text", return_value=8):
            with self.assertRaisesRegex(SystemExit, "Could not change"):
                self.run_cli("on", "usb")
        with self.assertRaisesRegex(SystemExit, "unavailable"):
            self.run_cli("on", "gps")
        with self.assertRaises(ValueError):
            aio.state_file("../another-device")
        self.usb.write_text("unknown\n")
        self.assertIsNone(aio.status()["power"]["usb"])
        with self.assertRaises(OSError):
            aio.set_power("usb", False)
        self.assertEqual(self.usb.read_text(), "unknown\n")
