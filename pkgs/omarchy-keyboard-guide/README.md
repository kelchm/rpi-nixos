# Keyboard guide for Omarchy

The centered guide opens with **Super+H**, the keyboard icon, or **Trigger → Hardware → Keyboard guide**. It shares the Omarchy keybindings sheet's surface and theme. Super+K still lists desktop shortcuts. Use left/right arrows or Tab and Shift+Tab to change layers. Tap a key to see its code, tap and hold behavior and any matching desktop shortcut. Esc or a tap outside the card closes it.

The guide shows a **reference layout**. It never reads keystrokes, queries USB devices or writes keyboard firmware. On each open it reads a Vial layout, then asks Hyprland for the connected keyboards and binding descriptions. This lets a Q20 using the left Alt/Super swap show the desktop modifier names. Without a matching keyboard the guide shows firmware labels. Open it again to refresh.

## Choose a starting point

The stock [Hackberry desktop](../../desktop/) uses the [manufacturer's Q20 layout](https://github.com/ZitaoTech/HackberryPiCM5/blob/479b852055ee31c6611b50ff1d67851e9b29ee4a/Keyboard/HackberryPi_CM5_Q20.vil). The optional [SpaceFN profile](../../desktop/hackberry/spacefn.nix) pairs a different reference layout with Q20-only workspace bindings. Use it only with a keyboard already configured to send those keys. Switching profiles does not reprogram the keyboard.

On an existing Nixarchy home, rebuild with the chosen profile and start a fresh session. If the icon isn't visible, use **Setup → Plugins** or run `omarchy plugin enable handheld.keys --section right`. The bar layout is seeded once and stays editable. The profile bindings load before your personal Hyprland bindings.

## Use another layout

Save a Vial export to `$XDG_CONFIG_HOME/handheld-keys/layout.vil` (normally `~/.config/handheld-keys/layout.vil`). Close and reopen the sheet. The **Local Vial** label indicates that this file took precedence. Remove it to resume using the packaged layout. Keep exports private because they may include macro text. The guide uses the layout matrix and tap dances only. A different reference file changes the display only. Configure actual shortcuts in Hyprland.

For a different keyboard, also supply `board.json` in that directory. Use the [Q20 example](../../desktop/hackberry/q20.json) as a guide. Each visible key is a zero-based `row,column` coordinate from the Vial matrix. Arrange these coordinates in physical rows. Optional widths are relative within a row, and names label the layers in index order. For example, this board displays three keys side by side.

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

Transparent keys are shown relative to the base layer. Shifted punctuation assumes US legends. Unrecognized codes retain their names. Desktop annotations cover unmodified and Super-only descriptions in the default submap, including common numeric keycodes. Use Super+K for the full list. The guide does not emulate simultaneous layers, arbitrary XKB rules, macros or combos.

## Configure the image

The [NixOS module](../../desktop/keyboard-guide.nix) is part of the shared handheld desktop. Hackberry enables it by default. Override `programs.handheldKeys.shortcut` with another Hyprland chord or `null` to use just the icon and menu. Set `enable = false` to omit the guide on a fresh image. Use `board` and `layout` for public JSON files and `bindings` for Hyprland Lua. Keep personal exports out of Nix inputs because the source file can enter the world-readable store.

The plugin directory needs the manifest, both QML files, guide.py, board.json and layout.json. The latter accepts the Vial layout and tap_dance fields plus optional profile and names. Python 3, hyprctl and the Omarchy shell are runtime dependencies. In a non-Nixarchy setup the toggle command is `omarchy-shell shell toggle handheld.keys '{}'`.
