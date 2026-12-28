# ClockworkPi uConsole CM5

Experimental NixOS 26.11 console image for a Raspberry Pi CM5 Lite. The reference build uses the Pi 6.18.65 kernel with 16 KiB pages. It has no desktop, radio applications, AIO configuration or fleet credentials.

The image booted twice from microSD on a CM5 Lite. A normal reboot between tests returned to NVMe. The rotated console, local password setup, root expansion and backlight adjustment worked. After provisioning the card, key-based SSH worked over the built-in 5 GHz Wi-Fi. The image ships without a Wi-Fi profile or authorized key.

The keyboard and trackball interfaces appeared in Linux. Physical pointer movement still needs testing. Switching to external power changed the reported charge state and current direction. The [battery percentage](#battery-percentage) needs separate verification. The optional USB MediaTek radio and external RTC did not appear in this test. Network time synchronized over Wi-Fi.

For the [HackerGadgets AIO V2](aio-v2/), use the separate AIO image or enable the board option in your own configuration. The standard image leaves those pins alone.

Both images enable [analog playback](audio/) through the on-board speakers and headphone jack. The carrier module exposes the same option independently of the AIO board or a desktop.

## Build and try the image

From the root of [rpi-nixos](https://github.com/kelchm/rpi-nixos), with flakes enabled and an `aarch64-linux` builder available, run the following commands.

```sh
nix build --accept-flake-config --no-update-lock-file .#packages.aarch64-linux.uconsole-cm5
zstd -t result/sd-image/nixos-uconsole-cm5.img.zst
zstd -d result/sd-image/nixos-uconsole-cm5.img.zst -o uconsole.img
```

The first build compiles a Pi kernel. To build just the kernel and modules, use `nix build --accept-flake-config --no-update-lock-file '.#packages.aarch64-linux.uconsole-cm5-kernel^out,modules'`. The image uses the platform pin and cached build inputs described in the [platform guide](../../../docs/platform-and-updates.md).

1. Back up the current installation. Write `uconsole.img` to a **spare** microSD card using the custom-image option in Raspberry Pi Imager. Skip OS customization. The image expands its root partition on first boot. Never put the appliance fleet key on this card. Never connect two cards or drives made from the same device's images at once. Linux finds them by label and could mount the wrong one.
2. Check the [boot order](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#BOOT_ORDER) before testing. A bootable NVMe drive can take priority over SD. Select the card [for one boot](#try-the-card-once-from-an-nvme-installation), or disconnect the original drive with power removed. Attach the external Wi-Fi antenna before powering on. The reference image selects it with `ant2`.
3. On the built-in console, set a password for `nixos`. Log in with that password. Use `sudo` for administration. If the setup prompt was interrupted, reboot the test card.
4. Check the mounted filesystems before changing anything. Expect `UC_ROOT` and `UC_BOOT` on the test media. Run `nmtui` to join a network.

```sh
findmnt -T /
ls /boot/firmware
findmnt -T /boot/firmware
lsblk -o NAME,LABEL,SIZE,MOUNTPOINTS
```

SSH waits for a nonempty `/home/nixos/.ssh/authorized_keys`. To opt in, place just your **public** key in a file named `authorized_keys` on the FAT partition. From the local `nixos` account on a fresh image, review the key before installing it.

```sh
ssh-keygen -lf /boot/firmware/authorized_keys
install -d -m 700 ~/.ssh
install -m 600 /boot/firmware/authorized_keys ~/.ssh/authorized_keys
sudo systemctl start sshd
sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

Verify the host fingerprint before connecting. The new system has its own host keys even if DHCP assigns it the original system's address. The account password is local only. The SSH service checks the home-directory key file again on reboot.

### Try the card once from an NVMe installation

On a CM5 with [`set_reboot_order` support](https://www.raspberrypi.com/documentation/computers/config_txt.html#set_reboot_order), the following commands request SD first, then NVMe, then USB for one reboot. Run them from the existing system with the verified card inserted and a way to power-cycle the device. The stock image needs local setup before it accepts SSH.

```sh
sudo vcmailbox 0x0003808b 4 4 0xf461 && sudo systemctl reboot
```

The bootloader clears the override when it reads it. If Linux hangs after the firmware hands off, power-cycle the device to use the saved boot order. A successful NixOS boot should show both `UC_ROOT` and `UC_BOOT` on the card.

If moving a NetworkManager profile between systems, check `nmcli device` first. The built-in radio appeared as `wld0` under NixOS. A profile restricted to `wlan0` would miss it. NetworkManager can [match the radio by its permanent MAC address](https://networkmanager.dev/docs/api/latest/settings-802-11-wireless.html) instead.

## Use the carrier module in another configuration

The subdirectory is an input-free flake. It expects [nvmd's Pi 5 base](https://github.com/nvmd/nixos-raspberrypi) and selects its `kernel` bootloader so each generation keeps its own device trees. The caller chooses the package set, filesystems, accounts, network, antenna and desktop.

```nix
# In the consumer's inputs
uconsole.url = "github:kelchm/rpi-nixos?dir=modules/hardware/uconsole-cm5";

# In the modules passed to nixos-raspberrypi.lib.nixosSystem
modules = [
  nixos-raspberrypi.nixosModules.raspberry-pi-5.base
  uconsole.nixosModules.uconsole-cm5
  ./local-configuration.nix
];
```

A path import of this directory works too. The [image configuration](../../../hosts/uconsole-cm5/default.nix) is a separate consumer. It keeps PCIe available for NVMe discovery and boots from the labeled media. No step migrates an existing NVMe system.

## What to check on hardware

- Cold boot to the rotated console. Confirm the full panel is visible, then test keyboard input, trackball events and backlight adjustment. Check `/sys/class/drm/*-DSI-*/status`, `/proc/bus/input/devices` and `brightnessctl -l`.
- Verify `/sys/class/power_supply/axp20x-battery/uevent` and `/sys/class/power_supply/axp22x-ac/online` on external power and battery. The console image sets no custom charging limits and starts no calibration or automatic low-battery shutdown.
- Check `nmcli device`, reconnect Wi-Fi, and verify the password survives a second boot. Check `systemctl --failed` and `journalctl -b -k`. Test clean poweroff and confirm the original system still boots when the card is removed.
- Before updating the Pi input, rerun `nix build --no-link --accept-flake-config .#checks.aarch64-linux.uconsole-cm5`. This applies the patches to the selected source files and checks the compiled overlay against the four CM5 base device trees. A full image build and a hardware boot test cover different failure modes.

## Battery percentage

Some AXP228 controllers keep reporting 100% during discharge even though voltage, current and AC detection work. The [battery driver patch](axp228-gauge.patch) checks for a specific failure. Both the combined gauge and the coulomb counter must report 100%, and the remaining charge count must clearly exceed the configured full count. The driver then uses the controller's separate open-circuit voltage (OCV) estimate for both capacity and full-charge detection. Linux, UPower and the desktop see the same percentage.

The fallback only reads the controller. It leaves charging limits, calibration and stored counts alone. If any supporting reading is missing or invalid, the original gauge result stands. No pack size or cell model is assumed.

```sh
cat /sys/class/power_supply/axp22x-ac/online
cat /sys/class/power_supply/axp20x-battery/{status,capacity,voltage_now,current_now}
journalctl -b -k -g 'AXP228 charge counter'
```

The driver logs the first use of the fallback. Watch the trend during normal use and charging. Voltage estimates can shift with load and temperature. A changing percentage alone cannot establish remaining runtime or verify the low-battery shutdown policy.

## Driver sources and scope

- [broke's 6.18.65 port of nixos-uconsole](https://github.com/broke/nixos-uconsole/commit/f02371eafaa3f08453b925ec88747c2aeedb43a8) supplies the CWU50 panel and OCP8178 backlight patches. A small local fix keeps GPIO detection as the fallback if the panel ID read fails.
- The in-tree AXP battery driver uses the [ClockworkPi driver's interpretation of the charge counters](https://github.com/ClusterM/ClockworkPi-linux/blob/160c4d1026fac287035b065ecd897b5feedeaa1a/drivers/power/supply/axp20x_battery.c#L284-L320) for the AXP228 fallback.
- [ClusterM's CM5 overlay](https://github.com/ClusterM/ClockworkPi-linux/blob/160c4d1026fac287035b065ecd897b5feedeaa1a/arch/arm/boot/dts/overlays/clockworkpi-uconsole-cm5-overlay.dts) puts the PMIC on RP1 I²C0 and leaves GPIO 2 for the PMIC interrupt. The build omits the battery-profile link so the driver does not program model-specific current and voltage limits. The overlay is compiled against the selected kernel's headers and installed alongside that generation's DTBs.
- The image uses Raspberry Pi's [December 9 BCM43455 firmware correction](https://github.com/RPi-Distro/firmware-nonfree/commit/ebc0604ca8fdb9be70de35de546a665c4b150788) while the Pi platform pins the affected November package. Other machines and consumers keep their own firmware selections.
