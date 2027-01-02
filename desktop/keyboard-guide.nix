{ config, lib, pkgs, ... }:
let
  cfg = config.programs.handheldKeys;
  inherit (lib) mkOption types;
  plugin = pkgs.runCommand "omarchy-keyboard-guide" { nativeBuildInputs = [ pkgs.jq ]; } ''
    mkdir "$out"
    cp ${../pkgs/omarchy-keyboard-guide}/{Guide.qml,GuideButton.qml,guide.py,manifest.json} "$out/"
    cp ${cfg.board} "$out/board.json"
    jq '{layout, tap_dance} + (if .names then {names} else {} end) + {profile: (.profile // "Preset")}' ${cfg.layout} > "$out/layout.json"
    ${pkgs.python3}/bin/python3 -I "$out/guide.py" --check
  '';
in {
  options.programs.handheldKeys = {
    enable = lib.mkEnableOption "the Omarchy keyboard guide";
    board = mkOption { type = types.path; description = "Physical keyboard rows and layer names (JSON)."; };
    layout = mkOption { type = types.path; description = "Public reference layout in Vial export format."; };
    bindings = mkOption {
      type = types.lines;
      default = "";
      description = "Hyprland Lua bindings loaded before user overrides.";
    };
    shortcut = mkOption {
      type = types.nullOr (types.strMatching "[a-zA-Z0-9_+: -]+");
      default = "SUPER + H";
      description = "Hyprland chord for the guide, or null for menu and bar only.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ pkgs.python3 ];
    home-manager.users.${config.programs.nixarchy.user}.programs.nixarchy.plugins."handheld.keys".src = plugin;
    programs.nixarchy.menu.extraEntries."trigger.hardware.keyboard-guide" = {
      icon = "󰌌";
      label = "Keyboard guide";
      description = "Explore keyboard layers and shortcuts";
      action = "nixarchy-plugin handheld.keys";
    };
  };
}
