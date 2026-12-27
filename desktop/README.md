# Omarchy on the uConsole CM5

This experimental microSD image targets the **CM5 Lite with the HackerGadgets AIO V2**. The original AIO has different wiring. For other boards, start with the [console image or carrier module](../modules/hardware/uconsole-cm5/) and leave the V2 outputs disabled.

[Nixarchy](https://github.com/olafkfreund/nixarchy/releases/tag/v4.6.1-3) packages Omarchy 4.6.1 for NixOS. The session uses Omarchy's Quickshell menu, app grid, bar, theme picker and lock screen. [omarchy.nix](omarchy.nix) selects the session and applications. [uconsole.nix](uconsole.nix) adapts them to the handheld. Neither the appliance flake nor the console images import this desktop.

## Build and sign in

Run from the repository root with a recent Nix with flakes enabled and an `aarch64-linux` builder. Keep the parent checkout available because the desktop flake imports it by relative path.

```sh
nix flake check ./desktop --all-systems --no-build --no-update-lock-file
nix build --no-link --no-update-lock-file ./desktop#checks.aarch64-linux.uconsole-cm5
nix build --no-update-lock-file ./desktop#packages.aarch64-linux.uconsole-cm5
zstd -d result/sd-image/nixos-uconsole-cm5-omarchy.img.zst -o uconsole.img
```

1. Use a spare card with room to expand. Follow the [carrier instructions](../modules/hardware/uconsole-cm5/#build-and-try-the-image) for flashing, antenna selection and boot order. A bootable NVMe drive may take priority. A one-time SD boot leaves that preference intact.
2. Set a password for `nixos` at the first console prompt. Enter that password again at the graphical login on tty1. The card ships without a Wi-Fi profile or SSH key. Join Wi-Fi in the network menu or with `nmtui`. SSH is key-only and waits for an authorized key.
3. For a text login, use **Ctrl+Alt+F2**. Return with **Ctrl+Alt+F1**. Inside the desktop use **right Alt** on the built-in keyboard and use the Fn layer for the function keys. The desktop remapping does not apply to the greeter or text consoles. Leaving the greeter clears any partly typed password.

## Find your way around

On the built-in keyboard **left Alt acts as Super** and Caps Lock acts as Ctrl. External keyboards keep their own Super key. The greeter and session both rotate DSI-2 to landscape. At 1.25× scale the 1280×720 panel has 1024×576 logical pixels.

| Shortcut | Action |
| --- | --- |
| Super+Space | Search the Omarchy menu |
| Super+Alt+Space | Browse apps |
| Super+K | Show shortcuts |
| Super+U | Open **uConsole Accessories** |
| Super+Enter | Open Foot |
| Super+Shift+B / F / N | Chromium / Folio / Neovim |
| Super+Shift+Q / W / T | Omacalc / Omawrite / btop |
| Super+Ctrl+T | Choose a theme |
| Super+Ctrl+L | Lock the session |
| Super+Q | Close the active window |

Click the **radio tower** in the bar, use **Super+U** or choose **Trigger → Hardware → uConsole Accessories**. Right-click the widget or press **I** in the popover to [change its icon](../pkgs/omarchy-uconsole-accessories/#choose-an-icon). Arrow keys or J/K move between switches. Space toggles the selected output. Turning off USB asks for confirmation because it can disconnect the internal Wi-Fi adapter. USB starts off. The external RTC is independent of the switches.

The [Omarchy widget](../pkgs/omarchy-uconsole-accessories/) uses the [same Linux controls](../modules/hardware/uconsole-cm5/aio-v2/) as the CLI and the optional GTK app. To keep the standalone app as well, set `programs.uconsole-aio-panel.enable = true;` in your host configuration. The console image still includes it by default.

### Upgrading an existing desktop

Home Manager installs the plugin, and fresh homes get its bar entry and shortcut. For an existing home, enable it in **Setup → Plugins** or run `omarchy plugin enable uconsole.accessories --section right`. In `~/.config/hypr/bindings.lua`, replace the old Super+U line with [the current binding](bindings.lua). Remove the old app's dock pin if you no longer install it. Any later changes to the bar layout remain yours.

The login and progress screens use the same accent. The first boot defaults to Tokyo Night blue. Changing themes updates the login palette for the next greeter. [login.nix](login.nix) also routes startup messages to the journal, where they remain available with `journalctl -b -t omarchy-greeter -t omarchy-session`. There can be a short blank frame when the desktop takes over the display.

To pin only the wordmark to a fixed color on both screens, add the following inside the package's `postInstall` in [uconsole.nix](uconsole.nix), after the `root` assignment, and rebuild. Substitute the same hex color on both lines.

```sh
substituteInPlace "$root/default/splash/ui/Splash.qml" \
  --replace-fail 'color: window.colors.accent' 'color: "#7aa2f7"'
substituteInPlace "$root/shell/startup-cover.qml" \
  --replace-fail '() => Commons.Color.accent' '() => "#7aa2f7"'
```

## Updates and recovery

The desktop uses NixOS generations. Keep a checkout of this repository for system changes. From its root, `nix build --no-update-lock-file ./desktop#packages.aarch64-linux.uconsole-cm5-system` builds the system without producing an image. On a matching installed card, use `sudo nixos-rebuild switch --flake ./desktop#uconsole-cm5` from a text console after logging out of the desktop. Reboot to load new AIO or audio overlays. Check the device's boot order before rebooting.

Use tty2 and `sudo nixos-rebuild list-generations` to inspect installed generations. If a previous generation worked, `sudo nixos-rebuild switch --rollback` switches back. A new card has no previous generation. Keep another bootable medium available.

Home Manager seeds editable settings on first use. Rebuilding or rolling back the system preserves those files, including any changes in `~/.config/hypr`, `~/.config/omarchy` and `~/.local/state/omarchy`. Back them up before migrating an existing desktop. The board entry lives in the generated menu defaults so the personal menu extension stays available.

## Hardware limits

The power panel shows the [battery driver's percentage](../modules/hardware/uconsole-cm5/#battery-percentage). A dash means the pack size or remaining time is unknown. The AXP driver can report a percentage without measuring usable energy in watt-hours.

Foot is the default terminal. Choose **Setup → Defaults → Terminal** or run `omarchy default terminal alacritty` for a GPU-accelerated terminal using OpenGL ES. The other installed choices are `ghostty` and `foot`. All three follow the active theme.

The CM5's V3D driver exposes desktop OpenGL 3.1. [Ghostty 1.4.0 requires OpenGL 4.3](https://github.com/ghostty-org/ghostty/blob/v1.4.0/src/renderer/OpenGL.zig#L35). Ghostty runs with Mesa software rendering. Its wrapper restores hardware rendering for child shells. Hyprland uses V3D.

The [analog audio module](../modules/hardware/uconsole-cm5/audio/) supplies speaker and jack playback through one output, **uConsole**. Lower it before connecting headphones. The CM5 path provides no microphone. Dictation requires a separate input device.

Some upstream shortcuts and menu entries require additional applications or a local Nixarchy configuration. The distributed image includes no repository checkout.
