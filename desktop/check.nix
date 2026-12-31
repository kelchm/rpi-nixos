{ base, host, name, aio ? false }:
let
  inherit (host) pkgs config;
  isUC = name == "uconsole";
  inherit (pkgs) lib;
  desktop = config.programs.nixarchy;
  user = config.home-manager.users.nixos;
  ssh = config.services.openssh.settings;
  login = config.services.greetd;
in
assert lib.assertMsg
  (config.boot.kernelPackages.kernel.drvPath == base.packages.aarch64-linux."${name}-cm5-kernel".drvPath
    && config.boot.loader.raspberry-pi.bootloader == "kernel"
    && config.boot.loader.raspberry-pi.useGenerationDeviceTree)
  "The desktop must keep the carrier kernel and per-generation device trees.";
assert lib.assertMsg
  (!isUC || (config.hardware.uconsole.audio.enable
    && config.hardware.uconsole.aioV2.enable == aio
    && (config.hardware.deviceTree.dtbSource ? aioOverlay) == aio
    && (config.users.groups ? uconsole-aio) == aio
    && lib.elem "uconsole-aio" config.users.users.nixos.extraGroups == aio
    && (user.programs.nixarchy.plugins ? "uconsole.accessories") == aio
    && (desktop.menu.extraEntries ? "trigger.hardware.uconsole") == aio
    && !(config.programs.uconsole-aio-panel.enable or false)
    && config.networking.hostName == (if aio then "uconsole-cm5" else "uconsole-cm5-stock")
    && config.image.baseName == (if aio then "nixos-uconsole-cm5-omarchy" else "nixos-uconsole-cm5-stock-omarchy")))
  "Keep analog audio on both uConsole images and limit accessories to AIO V2.";
assert lib.assertMsg
  (isUC || (!(config.hardware ? uconsole)
    && !(user.programs.nixarchy.plugins ? "uconsole.accessories")
    && user.programs.nixarchy.plugins ? "handheld.keys"
    && config.hardware.bluetooth.enable))
  "Keep Hackberry Bluetooth without the uConsole peripherals.";
assert lib.assertMsg
  (login.enable && login.settings.default_session.service == "nixarchy-greetd-greeter"
    && !(login.settings ? initial_session) && !config.services.displayManager.autoLogin.enable
    && !config.security.pam.services.nixarchy-greetd.allowNullPassword
    && config.systemd.services.greetd.unitConfig.ConditionPathExists == "/var/lib/${name}/password-set"
    && lib.elem "${name}-password.service" config.systemd.services.greetd.after
    && lib.elem "getty@tty2.service" config.systemd.targets.getty.wants
    && config.security.sudo.wheelNeedsPassword
    && config.services.openssh.enable && !ssh.PasswordAuthentication && !ssh.KbdInteractiveAuthentication
    && config.networking.firewall.enable
    && config.networking.firewall.allowedTCPPorts == config.services.openssh.ports
    && config.networking.firewall.allowedUDPPorts == [ ])
  "Keep the authenticated greeter, rescue console and card's SSH-only inbound policy.";
assert lib.assertMsg
  (desktop.enable && user.programs.nixarchy.enable
    && desktop.package.outPath == user.programs.nixarchy.package.outPath
    && desktop.menu.default == "omarchy"
    && desktop.apps.omacalc.enable && desktop.apps.omawrite.enable
    && !desktop.autoUpdate.enable && !desktop.binaryCaches)
  "The system and user session must share Omarchy and leave updates to NixOS.";
pkgs.runCommand "check-${name}-omarchy" {
  nativeBuildInputs = [ config.programs.hyprland.package pkgs.jq ];
  OMARCHY_PATH = desktop.tree;
  omarchyPackage = desktop.package;
  rebuild = user.programs.nixarchy.plugins."nixarchy.rebuild".src;
  systemPath = config.system.path;
} ''
  set -euo pipefail
  export HOME="$TMPDIR/home" XDG_RUNTIME_DIR="$TMPDIR/runtime"
  mkdir -p -m 700 "$HOME/.config" "$XDG_RUNTIME_DIR"
  cp -rL "$OMARCHY_PATH/config/." "$HOME/.config/"
  chmod -R u+w "$HOME"
  for lua in default/splash/greeter.lua config/hypr/hyprland.lua; do
    Hyprland --verify-config --config "$OMARCHY_PATH/$lua" |& tee parser.log
    grep -F 'config ok' parser.log
  done
  grep -F 'text: RebuildState.statusIcon' "$rebuild/Panel.qml"
  grep -F 'text: RebuildState.statusIcon' "$rebuild/RebuildView.qml"
  ui="$OMARCHY_PATH/default/splash/ui"
  grep -F 'omarchy-graphical-launch omarchy-greeter' "$omarchyPackage/libexec/nixarchy-greetd"
  grep -F 'omarchy-graphical-launch", "omarchy-session"' "$ui/greeter.qml"
  grep -F 'visible: !activeVt || activeVt === myVt' "$ui/greeter.qml"
  grep -F 'Commons.Color.accent' "$OMARCHY_PATH/shell/startup-cover.qml"
  if [ "${name}" = uconsole ]; then
    for lua in default/splash/greeter.lua config/hypr/monitors.lua; do
      grep -F 'output = "DSI-2"' "$OMARCHY_PATH/$lua"
    done
    grep -F 'clockworkpi-uconsole-keyboard' "$HOME/.config/hypr/input.lua"
  fi
  if ${lib.boolToString aio}; then
    sed '/^\/\//d' "$OMARCHY_PATH/default/omarchy/omarchy-menu.jsonc" | \
      jq -e 'has("trigger.hardware") and (."trigger.hardware.uconsole" |
        .icon == "󰐻" and .action == "nixarchy-plugin uconsole.accessories")'
    jq -e '[.bar.layout.right[] | select(.id == "uconsole.accessories")] | length == 1' \
      "$HOME/.config/omarchy/shell.json"
    test -x "$systemPath/bin/uconsole-aio"
    grep -F 'nixarchy-plugin uconsole.accessories' "$HOME/.config/hypr/bindings.lua"
  else
    test ! -e "$systemPath/bin/uconsole-aio"
    jq -e '[.bar.layout.right[].id] | index("uconsole.accessories") == null' "$HOME/.config/omarchy/shell.json"
    if grep -F 'uconsole.accessories' "$HOME/.config/hypr/bindings.lua" "$OMARCHY_PATH/default/omarchy/omarchy-menu.jsonc"; then
      exit 1
    fi
  fi
  if [ "${name}" = hackberry ]; then
    for lua in default/splash/greeter.lua config/hypr/monitors.lua; do
      grep -F 'output = "DPI-1"' "$OMARCHY_PATH/$lua"
    done
    grep -F 'zitaotech-hackberrypiq20' "$HOME/.config/hypr/input.lua"
    grep -F 'size = { 660, 580 }' "$OMARCHY_PATH/default/hypr/apps/system.lua"
    grep -Fx 'pad=5x5' "$HOME/.config/foot/foot.ini"
    jq -e '[.bar.layout.centerBegin[] | select(.id == "omarchy.indicators" and (.alwaysShow != true))] | length == 1' \
      "$HOME/.config/omarchy/shell.json"
    jq -e '[.bar.layout.right[].id] == ["omarchy.bluetooth", "omarchy.audio", "omarchy.network", "omarchy.monitor", "omarchy.power", "handheld.keys"]' \
      "$HOME/.config/omarchy/shell.json"
    grep -F 'require("default.hypr.handheld-keys")' "$OMARCHY_PATH/default/hypr/omarchy.lua"
    grep -F 'nixarchy-plugin handheld.keys' "$OMARCHY_PATH/default/hypr/handheld-keys.lua"
    sed '/^\/\//d' "$OMARCHY_PATH/default/omarchy/omarchy-menu.jsonc" | \
      jq -e '."trigger.hardware.keyboard-guide".action == "nixarchy-plugin handheld.keys"'
  fi
  test -x "$systemPath/bin/nixarchy-plugin"
  test ! -e "$systemPath/bin/uconsole-aio-panel"
  jq -r '.dock.pinned[]' "$HOME/.config/omarchy/shell.json" | while read -r app; do
    test -s "$systemPath/share/applications/$app.desktop" || { echo "Missing dock application $app"; exit 1; }
  done
  grep -F 'chromium-flags.conf' "$systemPath/bin/chromium"
  grep -Fx foot.desktop "$HOME/.config/xdg-terminals.list"
  for app in foot alacritty ghostty; do
    test -x "$systemPath/bin/$app"
  done
  grep -Fx text/plain=omarchy-launch-editor.desktop "$HOME/.config/mimeapps.list"
  "$systemPath/bin/ghostty" --help >/dev/null
  "$systemPath/bin/ghostty" --version
  "$systemPath/bin/ghostty" +validate-config
  "$systemPath/bin/ghostty" --config-file=/dev/null +validate-config
  touch "$out"
''
