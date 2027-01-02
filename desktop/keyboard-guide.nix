{ config, lib, pkgs, ... }:
let
  cfg = config.programs.handheldKeys;
  inherit (lib) mkOption types;
  plugin = pkgs.callPackage ../pkgs/omarchy-keyboard-guide { inherit (cfg) board layout; };
in {
  options.programs.handheldKeys = {
    enable = lib.mkEnableOption "the Omarchy keyboard guide";
    board = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = "Public physical key positions (JSON), or null to use the user's board.json.";
    };
    layout = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = "Public reference layout in Vial format, or null to use the user's layout.vil.";
    };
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
