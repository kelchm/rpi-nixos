# uConsole Accessories

This Omarchy 4.6 bar widget controls the four switched outputs on the HackerGadgets AIO V2. It also shows whether Linux found the external real-time clock. It requires a working `uconsole-aio` on the shell's `PATH` and GNU `timeout`. It has no Nix paths, direct GPIO access or background service.

## Install

The [uConsole desktop profile](../../desktop/) includes the widget. For another Omarchy installation, first verify that `uconsole-aio status --json` works as your desktop user. Copy this directory under the ID in [manifest.json](manifest.json) and enable it. From a checkout of this repository, run the following once.

```sh
plugins="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins"
mkdir -p "$plugins"
cp -R pkgs/omarchy-uconsole-accessories "$plugins/uconsole.accessories"
omarchy-shell shell rescanPlugins
omarchy plugin enable uconsole.accessories --section right
```

To install on Nixarchy with Home Manager instead, point `programs.nixarchy.plugins."uconsole.accessories".src` at this directory and enable the widget in **Setup → Plugins**. You can move the widget to the tray drawer or disable it without removing the CLI or any other front end.

Toggle the popover from a key binding with `omarchy-shell shell toggle uconsole.accessories '{}'`. Use Up/Down or J/K, then Space or Enter. Escape cancels the USB warning or closes the panel. The default USB action is Cancel.

## Choose an icon

Right-click the bar icon or press **I** with the popover open. Choose Radio tower, Expansion board, Sliders, Spectrum or Plug. Escape leaves the current choice alone. Omarchy saves the choice for the bar and popover in the widget's `icon` setting in `shell.json`. The Hardware menu and standalone GTK launcher retain their radio tower.

You can also use `omarchy bar set` with `radio` (default), `board`, `sliders`, `spectrum`, `plug` or one glyph supported by the bar font. Missing or invalid settings fall back to the radio tower.

```sh
omarchy bar set uconsole.accessories icon board
omarchy bar set uconsole.accessories icon radio
```

## Interface for other desktops

The [board backend](../../modules/hardware/uconsole-cm5/aio-v2/) is usable without Omarchy. The widget asks for `uconsole-aio status --json` on open, then refreshes every 1.5 seconds while visible. It sends explicit requests such as `uconsole-aio on gps --json`. The CLI reads the kernel state back and returns the same shape for both operations.

```json
{"power":{"usb":false,"gps":true,"lora":false,"sdr":null},"rtc":"rtc0"}
```

Power values are booleans or `null` for an unavailable output. The RTC is a Linux device name or `null`. A failed command returns a nonzero exit status. An interface should disable unavailable switches, show errors and recheck state before acting on an old confirmation. The GTK app and any future tray adapter can coexist with the bar widget. The optional desktop interfaces require no changes to the device tree.
