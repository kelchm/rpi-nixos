# Hackberry Pi CM5 Q20

Experimental NixOS support for the 720×720 DPI handheld with a Q20 keyboard and CM5 Lite. The carrier uses the stock Pi 5 kernel. The host adds NetworkManager, external antenna selection, Bluetooth and a local first-boot login. No appliance key or keyboard firmware update is required.

## Try the console image

From the repository root with flakes and an aarch64-linux builder, run

```sh
nix build --no-link --accept-flake-config --no-update-lock-file .#checks.aarch64-linux.hackberry-cm5
nix build --accept-flake-config --no-update-lock-file .#packages.aarch64-linux.hackberry-cm5
zstd -d result/sd-image/nixos-hackberry-cm5.img.zst -o hackberry.img
```

Write the image to a spare microSD card with Raspberry Pi Imager. Skip customization. Back up the existing installation first. Never connect two cards or drives made from the same device's images at once. Linux finds them by label and could mount the wrong one. On an NVMe-first CM5, follow the [one-time SD boot procedure](../uconsole-cm5/#try-the-card-once-from-an-nvme-installation). For Hackberry, expect **HB_ROOT** and **HB_BOOT** on that card. Verify both with `findmnt -T /`, `ls /boot/firmware` and `lsblk -f`. The next ordinary boot follows the saved firmware preference.

Choose a local password at the prompt and log in as `nixos`. Use `nmtui` to join Wi-Fi. SSH is key-only and waits for an authorized key. See the [public key setup](../uconsole-cm5/#build-and-try-the-image). The image selects the external antenna, matching the reference unit. Connect it before using Wi-Fi or Bluetooth. For the onboard antenna, disable the host’s `ant2` setting. Keep the header UART disabled because GPIO 14 and 15 drive the panel. The physical brightness control works independently of Linux on this revision.

## Use the carrier in a different NixOS host

```nix
# In the consuming flake's inputs
hackberry.url = "github:kelchm/rpi-nixos?dir=modules/hardware/hackberry-cm5";

# In nixos-raspberrypi.lib.nixosSystem
modules = [
  nixos-raspberrypi.nixosModules.raspberry-pi-5.base
  hackberry.nixosModules.hackberry-cm5
  ./local-configuration.nix
];
```

The [hardware overlay](hackberry-cm5.dts) is based on the [manufacturer's](https://github.com/ZitaoTech/HackberryPiCM5/blob/479b852055ee31c6611b50ff1d67851e9b29ee4a/Operating%20System/hackberrypi.dts), used under its MIT license. It adds the in-tree MAX17048 binding, so panel, touch and gauge share a single device tree. It uses the Q20's 36.832 MHz pixel clock and falling-edge interrupt on GPIO 27. Do not also load the [manufacturer's display overlay](https://github.com/ZitaoTech/HackberryPiCM5/tree/479b852055ee31c6611b50ff1d67851e9b29ee4a/Operating%20System), HyperPixel, or a second battery overlay. The Pi installer keeps the overlay with each kernel generation.

Check panel alignment, all four touch edges, keyboard and pointer input, Wi-Fi reconnect, Bluetooth audio, display wake and orderly poweroff on real hardware. The gauge can report voltage and capacity with an unknown charge state. Presence alone does not establish that the charger is connected.
