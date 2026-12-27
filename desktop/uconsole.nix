{ lib, pkgs, nixarchy, ... }:
let
  # The CM5 exposes desktop GL 3.1. Keep V3D for the compositor and apps,
  # but use Mesa software rendering for Ghostty's own OpenGL context.
  ghostty = pkgs.symlinkJoin {
    name = "ghostty-uconsole-${pkgs.ghostty.version}";
    paths = [ pkgs.ghostty ];
    postBuild = ''
      rm "$out/bin/ghostty"
      cat > "$out/bin/ghostty" <<'EOF'
      #!${pkgs.runtimeShell}
      # CLI actions reject window options. Anything after -e belongs to
      # the child command, even if it looks like a Ghostty action.
      for arg do
        case "$arg" in
          -e) break ;;
          +*|--help|-h|--version) exec ${pkgs.ghostty}/bin/ghostty "$@" ;;
        esac
      done
      # An empty value still leaves child shells on llvmpipe.
      export LIBGL_ALWAYS_SOFTWARE=1
      exec ${pkgs.ghostty}/bin/ghostty --env=LIBGL_ALWAYS_SOFTWARE=0 "$@"
      EOF
      chmod +x "$out/bin/ghostty"
      # Both activation paths name the binary by its absolute store path.
      for file in share/dbus-1/services/com.mitchellh.ghostty.service \
                  share/systemd/user/app-com.mitchellh.ghostty.service; do
        rm "$out/$file"
        substitute "${pkgs.ghostty}/$file" "$out/$file" \
          --replace-fail '${pkgs.ghostty}/bin/ghostty' "$out/bin/ghostty"
      done
    '';
  };

  # The greeter and the session each run Hyprland. Use the same NixOS
  # package as the portal and the compositor invoked by uwsm.
  desktop = (nixarchy.lib.overlayPkgs pkgs).omarchy.override { hyprland = pkgs.hyprland; };
  omarchy = desktop.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + (import ./login.nix { inherit pkgs; }) + ''
      root="$out/share/omarchy"
      # The greeter reads its own Lua configuration before login.
      cat ${./panel.lua} >> "$root/default/splash/greeter.lua"
      # Keep title bars and bottom controls on the 1024x576 logical panel.
      apps="$root/default/hypr/apps"
      substituteInPlace "$apps/system.lua" \
        --replace-fail 'size = { 875, 600 }' 'size = { 875, 480 }' \
        --replace-fail 'o.window("omacalc", { float = true })' \
          'o.window("omacalc", { float = true, center = true, size = { 400, 480 } })'
      substituteInPlace "$apps/captive-portal.lua" \
        --replace-fail 'size = { 900, 760 }' 'size = { 900, 480 }'
      substituteInPlace "$apps/localsend.lua" \
        --replace-fail 'size = { 1100, 700 }' 'size = { 900, 480 }'
      # The AXP driver has no energy_full measurement. UPower reports zero
      # for that missing field, which the power panel renders as a 0 Wh pack.
      substituteInPlace "$root/shell/plugins/panels/power/Panel.qml" \
        --replace-fail 'value: root.reading(root.batteryInfo.size)' \
          'value: !root.batteryInfo.size || root.batteryInfo.size === "0Wh" ? "—" : root.reading(root.batteryInfo.size)'
      # The session reads the user files after the distribution defaults.
      # Nixarchy seeds these files only when absent, so they stay editable.
      cat ${./panel.lua} >> "$root/config/hypr/monitors.lua"
      cat ${./keyboard.lua} >> "$root/config/hypr/input.lua"
      cat ${./bindings.lua} >> "$root/config/hypr/bindings.lua"
      ${pkgs.jq}/bin/jq -f ${./shell.jq} "$root/config/omarchy/shell.json" > shell.json
      install -m 644 shell.json "$root/config/omarchy/shell.json"
      echo foot.desktop > "$root/config/xdg-terminals.list"
      cat > "$root/config/mimeapps.list" <<'MIME'
      [Default Applications]
      x-scheme-handler/http=chromium-browser.desktop
      x-scheme-handler/https=chromium-browser.desktop
      text/html=chromium-browser.desktop
      text/plain=omarchy-launch-editor.desktop
      text/markdown=omawrite.desktop
      MIME
    '';
  });
in
{
  # The host forces the console image name at priority 50.
  image.baseName = lib.mkOverride 40 "nixos-uconsole-cm5-omarchy";
  boot.kernelPackages = pkgs.linuxPackages_rpi5;
  # Retain the console recovery build through several desktop updates.
  boot.loader.raspberry-pi.configurationLimit = lib.mkDefault 6;
  hardware.graphics.package = pkgs.mesa;
  # Alacritty offers a native GLES terminal alongside Foot and Ghostty.
  environment.systemPackages = [ pkgs.alacritty ghostty ];
  programs.hyprland.package = lib.mkForce pkgs.hyprland;
  programs.hyprland.portalPackage = lib.mkForce pkgs.xdg-desktop-portal-hyprland;
  programs.nixarchy.package = omarchy;
  programs.uconsole-aio-panel.enable = lib.mkDefault false;
  programs.nixarchy.menu.extraEntries."trigger.hardware.uconsole" = {
    icon = "󰐻";
    label = "uConsole Accessories";
    description = "Power for internal USB, GPS, LoRa and RTL-SDR";
    action = "nixarchy-plugin uconsole.accessories";
    when = "command -v uconsole-aio";
  };

  home-manager.users.nixos = { lib, ... }: {
    programs.nixarchy.package = omarchy;
    programs.nixarchy.plugins."uconsole.accessories".src = builtins.path {
      path = ../pkgs/omarchy-uconsole-accessories;
      filter = path: _: baseNameOf path != "README.md";
    };
    # These two defaults live in mutable state. Set them before the first
    # theme generation and preserve later changes made through the menu.
    home.activation.handheldDefaults =
      lib.hm.dag.entryBetween [ "nixarchySeed" ] [ "writeBoundary" ] ''
        state="$HOME/.local/state/omarchy"
        run mkdir -p "$state"/{defaults,theme-backgrounds}
        if [[ ! -e "$state/defaults/editor" ]]; then
          run ${pkgs.coreutils}/bin/install -m 644 ${pkgs.writeText "editor" "nvim\n"} "$state/defaults/editor"
        fi
        if [[ ! -e "$state/current/theme.name" && ! -e "$state/theme-backgrounds/tokyo-night" ]]; then
          run ${pkgs.bash}/bin/bash -c 'echo "$1/current/theme/backgrounds/2-quattro.webp" > "$1/theme-backgrounds/tokyo-night"' _ "$state"
        fi
      '';
  };
}
