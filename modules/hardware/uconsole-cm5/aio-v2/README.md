# HackerGadgets AIO V2 on the uConsole CM5

The [AIO V2](https://hackergadgets.com/pages/hackergadgets-uconsole-rtl-sdr-lora-gps-rtc-usb-hub-all-in-one-extension-board-setup-guide) has four independently powered outputs and an external real-time clock. Only enable this option for the V2 board. The original AIO has different wiring.

## Enable the board

For a new card, build `nix build --accept-flake-config --no-update-lock-file .#packages.aarch64-linux.uconsole-cm5-aio-v2` from the repository root. Follow the [uConsole setup guide](../README.md#build-and-try-the-image) using `result/sd-image/nixos-uconsole-cm5-aio-v2.img.zst`. The corresponding system closure is `.#packages.aarch64-linux.uconsole-cm5-aio-v2-system`.

For an existing configuration that imports the [carrier module](../README.md#use-the-carrier-module-in-another-configuration), enable the option and grant the intended local account access.

```nix
hardware.uconsole.aioV2.enable = true;
users.users.alice.extraGroups = [ "uconsole-aio" ];
```

Reboot into the new generation to load the device tree. The reference AIO image grants access to its `nixos` user. The group can switch these four outputs without sudo or general GPIO access.

## Open the control panel

The [Omarchy desktop](../../../../desktop/) uses a [native bar widget](../../../../pkgs/omarchy-uconsole-accessories/). Click the radio tower or press **Super+U**. The widget reads the same power state as the CLI. It has no persistent helper process.

On the AIO image, log in on the built-in console and run `uconsole-aio-panel`. It starts a private Wayland session on the rotated display. Use the trackball or the arrow keys and Space. Escape returns to the console. A compositor only runs while the panel is open.

In a desktop session, launch **uConsole Accessories** from the application menu or bind `uconsole-aio-panel` to a shortcut. It opens a normal window, uses the active Omarchy theme when present and defaults to Tokyo Night. Power changes made at the terminal appear in the panel too. Turning off internal USB from the panel requires confirmation.

The panel is optional for module users. Add `inputs.rpi-nixos.packages.aarch64-linux.uconsole-aio-panel` to `environment.systemPackages` if you import the repository's root flake as `rpi-nixos`. That package uses your existing display server. The hardware-only flake does not pull in a desktop. Use the CLI over SSH.

## Control power

The board module installs `uconsole-aio`. The same program is a standalone package at `packages.aarch64-linux.uconsole-aio`. On other Linux systems, install [aio.py](aio.py) as an executable named `uconsole-aio` on `PATH`. It needs Python 3 and the same regulator outputs and permissions. The CLI alone does not configure the GPIOs.

All four switches start **off** at boot. The kernel maintains their state until you switch them again or reboot.

| Output | GPIO | Controls |
| --- | ---: | --- |
| `usb` | 23 | Internal USB, including an attached Wi-Fi adapter |
| `gps` | 27 | GPS receiver |
| `lora` | 16 | LoRa module |
| `sdr` | 7 | RTL-SDR receiver |

```sh
uconsole-aio status
uconsole-aio on usb
uconsole-aio toggle gps
uconsole-aio off gps
uconsole-aio status --json
```

Unmount any attached storage and move your network connection off internal USB before powering it down. The [reference profile](../../../../hosts/uconsole-cm5/aio-v2.nix) lets NetworkManager handle USB Wi-Fi hotplug over D-Bus. It excludes USB adapters from a NixOS 26.11 rule that would otherwise restart the shared supplicant and briefly disconnect the built-in radio. If you import just the carrier module, check your network manager's hotplug behavior separately.

The [Linux regulator driver](https://github.com/raspberrypi/linux/blob/5eafcb4f0fe5b158f2c91895d337cbe93bc55cdb/drivers/regulator/userspace-consumer.c) owns each enable line. Avoid `pinctrl set` or other direct writes to those pins. In the JSON status, `power` maps each output to `true`, `false` or `null` for unavailable. Power on does not guarantee a driver has finished loading. Use `nmcli device` to check the USB radio. This module supplies power control only, with no GPS, LoRa or SDR applications.

The `rtc` field reports the external PCF85063A device name, or `null` if absent. The overlay disables the Pi RTC and places the external clock at address `0x51` on RP1 I²C6 (GPIOs 38 and 39). Targeting the bus explicitly avoids the CM4IO alias that points at the PMIC bus. The clock is independent of the four power switches. Check its time with `sudo hwclock --show` after synchronization.
