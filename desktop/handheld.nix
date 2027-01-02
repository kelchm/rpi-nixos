{ name, panel, keyboard, shell, shellArgs ? [ ], window, wideWindow, extraSetup }:
{ config, lib, pkgs, handheldUser, nixarchy, ... }:
let
  stock = name == "uconsole" && !config.hardware.uconsole.aioV2.enable;
  keys = config.programs.handheldKeys;
  guideBindings = pkgs.writeText "keyboard-guide.lua" (lib.optionalString (keys.shortcut != null) ''

    o.bind("${keys.shortcut}", "Keyboard guide", "nixarchy-plugin handheld.keys")
  '' + "\n" + keys.bindings + "\n");
  # The CM5 exposes desktop GL 3.1. Keep V3D for the compositor and apps,
  # but use Mesa software rendering for Ghostty's own OpenGL context.
  ghostty = pkgs.symlinkJoin {
    name = "ghostty-cm5-${pkgs.ghostty.version}";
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
      ${lib.optionalString config.programs.handheldLogin.enable ''
        patch --fuzz=0 -d "$root/bin" -p1 < ${./drive-password.patch}
        substituteInPlace "$root/bin/omarchy-drive-password" \
          --replace-fail '@pamtester@' '${lib.getExe pkgs.pamtester}' \
          --replace-fail '@owner@' ${lib.escapeShellArg (lib.escapeShellArg config.programs.nixarchy.user)}
      ''}
      # The greeter reads its own Lua configuration before login.
      cat ${panel} >> "$root/default/splash/greeter.lua"
      # Keep title bars and bottom controls on the handheld panel.
      apps="$root/default/hypr/apps"
      substituteInPlace "$apps/system.lua" \
        --replace-fail 'size = { 875, 600 }' 'size = { ${window} }' \
        --replace-fail 'o.window("omacalc", { float = true })' \
          'o.window("omacalc", { float = true, center = true, size = { 400, 480 } })'
      substituteInPlace "$apps/captive-portal.lua" \
        --replace-fail 'size = { 900, 760 }' 'size = { ${wideWindow} }'
      substituteInPlace "$apps/localsend.lua" \
        --replace-fail 'size = { 1100, 700 }' 'size = { ${wideWindow} }'
      # Some battery drivers have no energy_full measurement. UPower reports zero
      # for that missing field, which the power panel renders as a 0 Wh pack.
      substituteInPlace "$root/shell/plugins/panels/power/Panel.qml" \
        --replace-fail 'value: root.reading(root.batteryInfo.size)' \
          'value: !root.batteryInfo.size || root.batteryInfo.size === "0Wh" ? "—" : root.reading(root.batteryInfo.size)'
      # The session reads the user files after the distribution defaults.
      # Nixarchy seeds these files only when absent, so they stay editable.
      cat ${panel} >> "$root/config/hypr/monitors.lua"
      cat ${keyboard} >> "$root/config/hypr/input.lua"
      ${extraSetup}
      ${pkgs.jq}/bin/jq ${lib.escapeShellArgs (shellArgs ++ [ "-f" "${shell}" ])} "$root/config/omarchy/shell.json" > shell.json
      ${lib.optionalString keys.enable ''
        # Load before the editable hypr.bindings module on every session.
        cp ${guideBindings} "$root/default/hypr/handheld-keys.lua"
        echo 'require("default.hypr.handheld-keys")' >> "$root/default/hypr/omarchy.lua"
        ${pkgs.jq}/bin/jq '.bar.layout.right += [{id: "handheld.keys"}]' shell.json > guide.json
        mv guide.json shell.json
      ''}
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
  imports = [ ./keyboard-guide.nix ];

  # Without an explicit attribute, nixos-rebuild selects by hostname. Never
  # let a stock desktop resolve to the existing uconsole-cm5 AIO V2 target.
  networking.hostName = lib.mkIf stock (lib.mkOverride 90 "uconsole-cm5-stock");
  # The host forces the console image name at priority 50.
  image.baseName = lib.mkOverride 40 "nixos-${name}-cm5${lib.optionalString stock "-stock"}-omarchy";
  # An installed root already has an account and a partition layout. The
  # removable card's password prompt would contend with SDDM for tty1.
  sdImage.expandOnBoot = lib.mkIf config.programs.handheldLogin.enable false;
  systemd.services."${name}-password".enable = lib.mkIf config.programs.handheldLogin.enable false;
  boot.kernelPackages = pkgs.linuxPackages_rpi5;
  # Retain the console recovery build through several desktop updates.
  boot.loader.raspberry-pi.configurationLimit = lib.mkDefault 6;
  hardware.graphics.package = pkgs.mesa;
  # Alacritty offers a native GLES terminal alongside Foot and Ghostty.
  environment.systemPackages = [ pkgs.alacritty ghostty ];
  programs.hyprland.package = lib.mkForce pkgs.hyprland;
  programs.hyprland.portalPackage = lib.mkForce pkgs.xdg-desktop-portal-hyprland;
  programs.nixarchy.package = omarchy;
  home-manager.users.${handheldUser} = { lib, ... }: {
    programs.nixarchy.package = omarchy;
    # These two defaults live in mutable state. Set them before the first
    # theme generation and preserve later changes made through the menu.
    home.activation.handheldDefaults =
      lib.hm.dag.entryBetween [ "nixarchySeed" ] [ "writeBoundary" ] ''
        ${lib.optionalString config.programs.handheldLogin.enable ''
          # Set the Secret Service alias before the desktop can seed a
          # different default. Never replace an existing default.
          keyrings="$HOME/.local/share/keyrings"
          if [[ ! -e "$keyrings/default" && ! -L "$keyrings/default" ]]; then
            run mkdir -p -m 700 "$keyrings"
            run ${pkgs.coreutils}/bin/cp -n ${pkgs.writeText "default-keyring" "login\n"} "$keyrings/default"
          fi
        ''}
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
