# Keyboard guide for Omarchy

Click the keyboard icon to see a Vial keyboard's layers, tap and hold actions, and matching Hyprland shortcuts. The guide reads a reference layout when you open it. It never reads keystrokes or writes keyboard firmware.

## Install on Omarchy

Use Omarchy 4.6 with its Quickshell bar, jq and Python 3.9 or newer. Hyprland's `hyprctl` provides optional desktop labels. No NixOS configuration or particular keyboard is required. The [Hackberry image](../../desktop/) already includes the plugin.

From the repository root in an Omarchy session, run the following as your desktop user.

```sh
./pkgs/omarchy-keyboard-guide/install.sh
```

This validates the plugin, installs four runtime files in `~/.config/omarchy/plugins/handheld.keys`, rescans the shell and puts the icon on the right. It leaves existing installations and layouts alone. If the shell was unavailable or discovery timed out after the copy, run `omarchy-shell shell rescanPlugins` followed by `omarchy plugin enable handheld.keys --section right`.

For a custom shortcut, bind `omarchy-shell shell toggle handheld.keys '{}'` in Hyprland. The handheld desktop adds **Super+H** and **Trigger → Hardware → Keyboard guide**. A standalone install leaves your shortcuts and menu alone.

## Supply a keyboard

The standalone plugin gets its two files from `${XDG_CONFIG_HOME:-$HOME/.config}/handheld-keys/`. On the handheld images, either local file overrides its corresponding preset. Keep Vial exports private because they may include macro text.

1. Save the keyboard's Vial export as `layout.vil`.
2. Describe its physical keys in `board.json`. For a Q20, copy [q20.json](../../desktop/hackberry/q20.json). For other keyboards, lay out zero-based `row,column` coordinates from the Vial matrix in physical rows. Each coordinate must exist on every layer. Optional widths are relative within a row.
3. Check the files with `python3 -I ~/.config/omarchy/plugins/handheld.keys/guide.py --check`. Success is silent. Close and reopen the guide after editing.

For example, a three-key pad could use this `board.json`. The optional `device` matches a keyboard name from `hyprctl -j devices`. Layer names follow the order in the export.

```json
{
  "name": "Macro pad",
  "device": "example-macropad",
  "rows": [["0,0", "0,1", "0,2"]],
  "widths": {"0,1": 2},
  "names": ["Base", "Media"],
  "labels": {"KC_MPLY": "Play"}
}
```

A matching sample `layout.vil` for trying the guide without a keyboard is shown below. Use this only as a reference for the guide.

```json
{"layout": [[["KC_A", "MO(1)", "KC_B"]], [["KC_MPRV", "KC_MPLY", "KC_MNXT"]]]}
```

## Read the guide

Use ← and → or Tab and Shift+Tab to change layers. Tap a key to see its code and shortcuts. Esc or a tap outside closes the guide. **Local Vial** identifies a personal layout. A matching keyboard lets the guide account for the desktop Alt/Super swap.

Transparent keys inherit the base layer. Shifted punctuation assumes US legends. Unknown codes keep their names. Shortcut annotations cover unmodified and Super-only descriptions in the default submap, including common numeric keycodes. Use **Super+K** for the full shortcut list. The guide does not emulate simultaneous layers, arbitrary XKB rules, macros or combos.

## Install with Nixarchy

For an existing Nixarchy home, add the [desktop flake](../../desktop/) as `desktop`. Use this Home Manager configuration in place of the installer, then start a fresh session and enable the widget in **Setup → Plugins**.

```nix
home.packages = [ pkgs.python3 ];
programs.nixarchy.plugins."handheld.keys".src =
  desktop.packages.${pkgs.stdenv.hostPlatform.system}.omarchy-keyboard-guide;
```

The package is available on `aarch64-linux` and `x86_64-linux`. To package a public preset, use `pkgs.callPackage ./pkgs/omarchy-keyboard-guide { board = ./board.json; layout = ./layout.vil; }` from the repository root. Keep personal exports out of Nix inputs because the entire source file can enter the world-readable store.

The [handheld module](../../desktop/keyboard-guide.nix) exposes `programs.handheldKeys`. Set `enable` to turn it on, `shortcut` to a Hyprland chord or `null`, and `bindings` to Lua loaded before your own bindings. Omit `board` and `layout` to use local files. Hackberry defaults to the [manufacturer's Q20 layout](https://github.com/ZitaoTech/HackberryPiCM5/blob/479b852055ee31c6611b50ff1d67851e9b29ee4a/Keyboard/HackberryPi_CM5_Q20.vil). The optional [SpaceFN profile](../../desktop/hackberry/spacefn.nix) pairs a different layout with Q20 workspace bindings. Use it only with a keyboard already configured to send those keys.

## Remove or update

For a manual install, run `omarchy plugin remove handheld.keys`. For an update, rerun the installer from the new checkout after removal. Personal layout files live outside the plugin directory. For a managed install, disable the widget and remove the Home Manager entry or set `programs.handheldKeys.enable = false;` in the handheld profile, then rebuild.
