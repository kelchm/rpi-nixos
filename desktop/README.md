# Omarchy on CM5 handhelds

Choose the image matching your handheld. These are experimental builds. The two uConsole images share their disk labels, so connect only one at a time.

- **[Hackberry Pi CM5 Q20](../modules/hardware/hackberry-cm5/)** uses the stock Pi kernel, a 720×720 touch display and Bluetooth audio. Hover just left of the clock to reveal inactive indicators. Click the coffee cup to toggle Stay Awake. Open Display between Network and Power or press **Super+Ctrl+D**. Use the physical brightness button on the Q20. Use the [Q20 settings](hackberry/) for display and keyboard changes.
- **[uConsole CM5 Lite](../modules/hardware/uconsole-cm5/)** uses `uconsole-cm5-stock` for the rotated panel, built-in keyboard and analog audio. The hostname is also `uconsole-cm5-stock`, so a rebuild by hostname keeps the stock configuration. Choose this image when the expansion bay is empty or you are unsure which board you have.
- **[uConsole with HackerGadgets AIO V2](../modules/hardware/uconsole-cm5/aio-v2/)** keeps the existing `uconsole-cm5` target. It adds the external RTC and four power switches. Only use it with V2. The original AIO has different wiring.

[Nixarchy](https://github.com/olafkfreund/nixarchy/releases/tag/v4.6.1-3) packages Omarchy 4.6.1 for NixOS. The session uses Omarchy's Quickshell menu, app grid, bar, theme picker and lock screen. [omarchy.nix](omarchy.nix) selects the session and applications. [handheld.nix](handheld.nix) shares the login fixes, graphics choices, terminal and initial theme. [uconsole.nix](uconsole.nix) adds the accessory controls when AIO V2 is enabled. Neither the appliance flake nor the console images import this desktop.

## Build and sign in

Run from the repository root with a recent Nix with flakes enabled and an `aarch64-linux` builder. Keep the parent checkout available because the desktop flake imports it by relative path.

```sh
device=hackberry-cm5  # or uconsole-cm5-stock, or uconsole-cm5 for AIO V2
nix flake check ./desktop --all-systems --no-build --accept-flake-config --no-update-lock-file
nix build --no-link --accept-flake-config --no-update-lock-file ./desktop#checks.aarch64-linux.$device
nix build --accept-flake-config --no-update-lock-file ./desktop#packages.aarch64-linux.$device
zstd -d result/sd-image/nixos-$device-omarchy.img.zst -o "$device.img"
```

1. Write the resulting `$device.img` to a spare card with room to expand. Use the desktop image when following the [Hackberry](../modules/hardware/hackberry-cm5/) or [uConsole](../modules/hardware/uconsole-cm5/#build-and-try-the-image) instructions for flashing, antenna selection and boot order. A bootable NVMe drive may take priority. A one-time SD boot leaves that preference intact.
2. Set a password for `nixos` at the first console prompt. Enter that password again at the graphical login on tty1. The card ships without a Wi-Fi profile or SSH key. Join Wi-Fi in the network menu or with `nmtui`. SSH is key-only and waits for an authorized key.
3. For a text login, use **Ctrl+Alt+F2**. Return with **Ctrl+Alt+F1**. On the uConsole desktop use **right Alt** and the Fn layer for the function keys. Keep a USB keyboard available for rescue shortcuts if a built-in layout lacks those keys. The desktop remapping does not apply to the greeter or text consoles. Leaving the greeter clears any partly typed password.

**If the Hackberry keyboard and trackpad both stop responding**, check the [left red keyboard switch](https://github.com/ZitaoTech/HackberryPiCM5/blob/main/Troubleshoot/README.md). It routes both devices between the CM5 and the external USB-C port. Toggle it, wait a few seconds and try moving the pointer. Once the pointer returns, type your password at the existing prompt. You can check for both inputs over SSH with `grep HACKBerryPiQ20 /proc/bus/input/devices`.

## Use the desktop in your own NixOS host

The desktop flake exports `nixosModules.uconsole-cm5` and `nixosModules.hackberry-cm5`. Each includes Nixarchy and its Home Manager integration. Pair one with the matching carrier and the Pi 5 base. You supply your own account, filesystems, firmware selection and network configuration. No image builder, password setup service, encrypted login, SSH server or fleet credentials are required.

For example, in a host flake with an existing normal user called `alice` in `configuration.nix`, use the following inputs and modules.

```nix
{
  inputs = {
    desktop.url = "github:kelchm/rpi-nixos?dir=desktop";
    carrier.url = "github:kelchm/rpi-nixos?dir=modules/hardware/uconsole-cm5";
  };

  outputs = { desktop, carrier, ... }:
    let
      inherit (desktop.inputs.base.inputs) nixpkgs nixos-raspberrypi;
    in {
      nixosConfigurations.handheld = nixos-raspberrypi.lib.nixosSystem {
        inherit nixpkgs;
        trustCaches = false;
        modules = [
          nixos-raspberrypi.nixosModules.raspberry-pi-5.base
          carrier.nixosModules.uconsole-cm5
          desktop.nixosModules.uconsole-cm5
          ./configuration.nix
          { programs.nixarchy.user = "alice"; }
        ];
      };
    };
}
```

For a Hackberry Q20, replace all three instances of `uconsole-cm5` with `hackberry-cm5`. Set `programs.handheldKeys.enable = false;` to omit the keyboard guide. On uConsole, enable [analog audio](../modules/hardware/uconsole-cm5/audio/) separately. The [AIO V2 option](../modules/hardware/uconsole-cm5/aio-v2/) brings in the widget and shortcut. Grant the intended user the `uconsole-aio` group to control it.

Keep a single Nixarchy and Home Manager import. The desktop provides the CM5 graphics stack, a graphical login, the board's panel and keyboard settings, and defaults for the selected user's home. An explicit `home.stateVersion` takes precedence. Without one it follows `system.stateVersion`.

**Check your network policy before switching.** Unlike the [reference images](image.nix), these modules leave Nixarchy's network defaults in effect. The pinned version enables NetworkManager's connectivity check against `ping.omacom.io` and adds TCP and UDP port 53317 for LocalSend. Review `networking.networkmanager.settings.connectivity` and `networking.firewall` in the evaluated host. The [independent host checks](check-consumer.nix) exercise both profiles with local settings.

## One prompt on an installed encrypted root

The SD images keep greetd and first-boot password setup. The optional [encrypted login profile](encrypted-login.nix) uses SDDM for a single-user installation. It disables card expansion and the card password prompt. It does **not** partition a drive or create credentials.

Enable `programs.handheldLogin.enable = true;` in the installed system alongside a directly mapped LUKS root. For example, a mapping named `root` in `boot.initrd.luks.devices` needs `fileSystems."/".device = "/dev/mapper/root";`. Provision the local desktop account before boot. Use the same password for that account, the owner's LUKS2 passphrase and the encrypted GNOME **Login** keyring. Keep credentials out of the flake and the Nix store. A separate recovery passphrase should be different.

On the first automatic login attempt, [systemd supplies the cached unlock password](https://man7.org/linux/man-pages/man8/pam_systemd_loadkey.8.html). PAM checks the desktop account before it tries to unlock the keyring. A recovery passphrase, a missing boot password or a later display-manager restart should lead to the ordinary greeter. This setup provides one factor. Anyone who knows the shared password can open the disk and sign in.

Profiles without a default collection select **Login** for apps. An existing default is preserved, and other collections are left alone. Check the default in **Passwords and Keys** before migrating application data. A separate keyring password may still trigger an app prompt.

The SDDM fallback uses Nixarchy's theme. The card's greetd-specific fixes for focus, VT switching and panel orientation do not apply to SDDM. Check the fallback screen and keyboard on the target hardware before relying on it, especially on the rotated uConsole panel.

### Installed Hackberry configuration

Use `lib.mkHackberryInstall` from the desktop flake to build a system for an already partitioned CM5 Q20. The example below assumes a checkout named `source` beside the local flake. Replace the example account and both filesystem identifiers. Use the UUID of the **outer LUKS2 container** and the volume ID of the **FAT32 firmware partition**. The filesystem inside the encrypted mapping must be ext4.

```nix
{
  inputs.desktop.url = "path:./source/desktop";
  outputs = { desktop, ... }: {
    nixosConfigurations.hackberry-cm5 = desktop.lib.mkHackberryInstall {
      user = "operator";
      luksUUID = "aaaa1111-bbbb-2222-cccc-3333dddd4444";
      firmwareUUID = "DEAD-BEEF";
      spaceFN = true;
      modules = [ ./nixarchy-apps.nix ];
    };
  };
}
```

Store that flake and its lock file under `~/nixos` for the installed user. Start `nixarchy-apps.nix` with `{ ... }: { }` so **Install → Apply changes** has an imported module to replace. Use `spaceFN = true` only with the matching Q20 layout. Additional NixOS modules can go in the same list.

Build `nixosConfigurations.hackberry-cm5.config.system.build.toplevel` from the local flake. The installed system reuses the card's kernel and generation loader. It mounts the FAT partition at `/boot/firmware` and expects the decrypted root at `/dev/mapper/hb-root`. Build the system closure for `nixos-install --system`. Writing an SD image cannot create this layout.

The installed system asks for the disk password on Nixarchy's boot screen. Press **Esc** to switch between that screen and a text prompt. The SD images keep the text console. The boot screen uses the default Tokyo Night colors and does not follow later theme changes.

The installer must provision the account password, networking and any SSH public keys separately. The account starts locked and the SD first-boot password prompt is disabled. Keep an independently bootable rescue card. Verify a keyboard prompt in the initrd and test the firmware boot path before relying on remote access.

### Hackberry suspend preview

The installed Q20 profile can opt into Raspberry Pi's [suspend-to-RAM preview](https://www.raspberrypi.com/news/suspend-to-ram-comes-to-raspberry-pi-5/). In a separate copy of the local flake, add `suspendPreview = true;` alongside `spaceFN` in the `mkHackberryInstall` arguments. Build the system closure and retain the working boot files before trying the new kernel. The option selects the BCM2712 6.18.67 kernel and matching firmware package for that configuration. It does not flash the EEPROM, change idle timers or schedule a wake.

Check the [firmware requirements and wake sources](https://forums.raspberrypi.com/viewtopic.php?t=402132) before a trial. The bootloader date alone is insufficient. On the device, `od -An -tx1 /proc/device-tree/chosen/bootloader/suspend-to-ram` should show `00 00 00 01`. After booting the preview, verify that `/sys/power/state` offers `mem`, `/sys/power/mem_sleep` offers `deep` and logind reports suspend available. The build checks the kernel configuration, but hardware resume is a separate test.

Keep local access and a known-good boot path for the first test. Use an RTC alarm with no other alarm pending. Check that the session locks before sleep, the boot ID stays the same across wake, and the display, backlight, keyboard, trackpad, touch, NVMe, Wi-Fi and Bluetooth recover. The USB Q20 cannot be assumed to wake the CM5. Verify timed wake and a physical wake source before considering unattended idle suspend.

### Changing the password

Use **Update → Password** in the desktop or run `omarchy-drive-password --login` as the desktop owner. Keep the old password until a reboot confirms that your apps can still use their saved data. Running `passwd` alone leaves the disk unchanged. Resetting the account as root also leaves the keyring unchanged.

The menu checks the current password against the account and the disk, changes the disk first and then uses the user's PAM password stack to update the account and keyring. These are separate writes. If interrupted, run the same command again. Supply the password that currently unlocks the disk and, if prompted, the previous login password. After a disk-only change you can still use the old login password at the greeter or on tty2.

If the account already changed but the keyring still asks for its old password, open **Passwords and Keys**, choose **Login → Change Password** and enter the old and new passwords. Deleting the collection can lose saved app credentials. The same warning applies to an existing, separately named keyring. The profile leaves those collections alone.

## Find your way around

On both built-in keyboards **left Alt acts as Super** in the desktop. External keyboards keep their usual mapping. Hackberry uses DPI-1 at native scale. On the uConsole, Caps Lock also acts as Ctrl, and both the greeter and session rotate DSI-2 to landscape. At 1.25× scale the 1280×720 panel has 1024×576 logical pixels.

| Shortcut | Action |
| --- | --- |
| Super+Space | Search the Omarchy menu |
| Super+Alt+Space | Browse apps |
| Super+K | Show shortcuts |
| Super+H | [Keyboard guide](../pkgs/omarchy-keyboard-guide/) on Hackberry |
| Super+U | Open **uConsole Accessories** (AIO V2 only) |
| Super+Enter | Open Foot |
| Super+Shift+B / F / N | Chromium / Folio / Neovim |
| Super+Shift+Q / W / T | Omacalc / Omawrite / btop |
| Super+Ctrl+T | Choose a theme |
| Super+Ctrl+L | Lock the session |
| Super+Q | Close the active window |

### Hackberry keyboard profiles

On the Q20 desktop, hold the key immediately left of Space and press **H**. You can also tap the keyboard icon. The [guide](../pkgs/omarchy-keyboard-guide/) accepts a local Vial export and follows the desktop Alt/Super swap.

The stock `hackberry-cm5` image assumes the factory keyboard layout. For a Q20 that already uses the [SpaceFN map](hackberry/spacefn.jq), build the matching desktop from the repository root. Use a separate output link because both profiles use the same image filename.

```sh
nix build --accept-flake-config --no-update-lock-file --out-link result-spacefn \
  ./desktop#nixosConfigurations.hackberry-cm5-spacefn.config.system.build.sdImage
```

In this profile, holding Space and tapping its left or right neighbor sends F13 or F14. Only the built-in Q20 gets the corresponding previous/next workspace actions. The keyboard itself supplies Space+W/A/S/D for arrows and Space+Q/E for Home/End. Rebuild an installed SpaceFN host with `./desktop#hackberry-cm5-spacefn` to retain these bindings. Neither profile writes to the keyboard.

### uConsole accessories on AIO V2

Click the **radio tower** in the bar, use **Super+U** or choose **Trigger → Hardware → uConsole Accessories**. Right-click the widget or press **I** in the popover to [change its icon](../pkgs/omarchy-uconsole-accessories/#choose-an-icon). Arrow keys or J/K move between switches. Space toggles the selected output. Turning off USB asks for confirmation because it can disconnect the internal Wi-Fi adapter. USB starts off. The external RTC is independent of the switches.

The [Omarchy widget](../pkgs/omarchy-uconsole-accessories/) uses the [same Linux controls](../modules/hardware/uconsole-cm5/aio-v2/) as the CLI and the optional GTK app. To keep the standalone app as well, set `programs.uconsole-aio-panel.enable = true;` in your host configuration. The console image still includes it by default.

### Upgrading an existing AIO V2 desktop

Home Manager installs the plugin, and fresh homes get its bar entry and shortcut. For an existing home, enable it in **Setup → Plugins** or run `omarchy plugin enable uconsole.accessories --section right`. In `~/.config/hypr/bindings.lua`, replace the old Super+U line with [the current binding](bindings.lua). Remove the old app's dock pin if you no longer install it. Any later changes to the bar layout remain yours.

If you remove the board, disable the widget and remove that binding before switching to `uconsole-cm5-stock`. Reboot to load the stock device tree. Rebuilding preserves your editable bar and shortcut files.

### Login theme

The login and progress screens use the same accent. The first boot defaults to Tokyo Night blue. Changing themes updates the login palette for the next greeter. [login.nix](login.nix) also routes startup messages to the journal, where they remain available with `journalctl -b -t omarchy-greeter -t omarchy-session`. There can be a short blank frame when the desktop takes over the display.

To pin only the wordmark to a fixed color on both screens, add the following inside the package's `postInstall` in [handheld.nix](handheld.nix), after the `root` assignment, and rebuild. Substitute the same hex color on both lines.

```sh
substituteInPlace "$root/default/splash/ui/Splash.qml" \
  --replace-fail 'color: window.colors.accent' 'color: "#7aa2f7"'
substituteInPlace "$root/shell/startup-cover.qml" \
  --replace-fail '() => Commons.Color.accent' '() => "#7aa2f7"'
```

## Updates and recovery

The desktop uses NixOS generations. Keep a checkout of this repository for system changes. With `device` set as above, `nix build --accept-flake-config --no-update-lock-file ./desktop#packages.aarch64-linux.$device-system` builds the system without producing an image. On a matching installed card, use `sudo nixos-rebuild switch --flake ./desktop#$device` from a text console after logging out of the desktop. Reboot to load new AIO or audio overlays. Check the device's boot order before rebooting.

Use tty2 and `sudo nixos-rebuild list-generations` to inspect installed generations. If a previous generation worked, `sudo nixos-rebuild switch --rollback` switches back. A new card has no previous generation. Keep another bootable medium available.

Home Manager seeds editable settings on first use. Rebuilding or rolling back the system preserves those files, including any changes in `~/.config/hypr`, `~/.config/omarchy` and `~/.local/state/omarchy`. Back them up before migrating an existing desktop. The board entry lives in the generated menu defaults so the personal menu extension stays available.

## Hardware limits

The Hackberry MAX17048 can report an unknown charge state. On the uConsole the power panel shows the [battery driver's percentage](../modules/hardware/uconsole-cm5/#battery-percentage). A dash means the pack size or remaining time is unknown. The AXP driver can report a percentage without measuring usable energy in watt-hours.

Foot is the default terminal. Choose **Setup → Defaults → Terminal** or run `omarchy default terminal alacritty` for a GPU-accelerated terminal using OpenGL ES. The other installed choices are `ghostty` and `foot`. All three follow the active theme.

The CM5's V3D driver exposes desktop OpenGL 3.1. [Ghostty 1.4.0 requires OpenGL 4.3](https://github.com/ghostty-org/ghostty/blob/v1.4.0/src/renderer/OpenGL.zig#L35). Ghostty runs with Mesa software rendering. Its wrapper restores hardware rendering for child shells. Hyprland uses V3D.

The uConsole [analog audio module](../modules/hardware/uconsole-cm5/audio/) supplies speaker and jack playback through one output, **uConsole**. Lower it before connecting headphones. The CM5 path provides no microphone. Dictation requires a separate input device.

Some upstream shortcuts and menu entries require additional applications. Nixarchy’s **Install → Apply changes** needs a writable flake that imports its generated selection. The image ships without that checkout. Selecting an app queues it in the home directory, but Apply cannot install it on a fresh card. Changing permissions on `/etc/nixos` alone will not provide a configuration. Use the rebuild instructions above for changes to the image profile.
