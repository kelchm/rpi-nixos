#!/usr/bin/env -S python3 -I
"""HackerGadgets AIO V2 power controls, backed by Linux regulator outputs."""

import argparse
import json
import sys
from pathlib import Path


OUTPUTS = ("usb", "gps", "lora", "sdr")
DRIVER = Path("/sys/bus/platform/drivers/reg-userspace-consumer")
RTC = Path("/sys/class/rtc")


def state_file(name):
    if name not in OUTPUTS:
        raise ValueError(f"Unknown output: {name}")
    return DRIVER / f"uconsole-aio-{name}" / "state"


def power(name):
    value = state_file(name).read_text().strip()
    if value not in ("enabled", "disabled"):
        raise OSError(f"Unexpected {name} power state: {value!r}")
    return value == "enabled"


def set_power(name, enabled):
    power(name)  # Check for an unavailable or invalid output before writing.
    # Let the kernel serialize writes and check permissions even for a no-op.
    state_file(name).write_text("enabled\n" if enabled else "disabled\n")
    # The kernel reports a successful write even if the regulator failed.
    if power(name) != enabled:
        raise OSError(f"Could not change {name} power")


def clock():
    for name in sorted(RTC.glob("rtc*/name")):
        try:
            if name.read_text().startswith("rtc-pcf85063"):
                return name.parent.name
        except OSError:
            continue
    return None


def status():
    states = {}
    for name in OUTPUTS:
        try:
            states[name] = power(name)
        except OSError:
            states[name] = None
    return {"power": states, "rtc": clock()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("status", "on", "off", "toggle"),
                        nargs="?", default="status")
    parser.add_argument("output", choices=OUTPUTS, nargs="?")
    parser.add_argument("--json", action="store_true", help="print all states as JSON")
    args = parser.parse_args()
    if (args.action == "status") != (args.output is None):
        parser.error("use status by itself, or on/off/toggle with an output")
    if args.output:
        try:
            on = not power(args.output) if args.action == "toggle" else args.action == "on"
            set_power(args.output, on)
        except PermissionError:
            sys.exit("Permission denied. Join the uconsole-aio group and log in again.")
        except FileNotFoundError:
            sys.exit("Power switch unavailable. Check the AIO V2 overlay and driver.")
        except OSError as error:
            sys.exit(str(error))
    info = status()
    if args.json:
        print(json.dumps(info))
    else:
        for name, on in info["power"].items():
            print(f"{name:7} " + {True: "on", False: "off", None: "unavailable"}[on])
        print("rtc     " + (info["rtc"] or "unavailable"))


if __name__ == "__main__":
    main()
