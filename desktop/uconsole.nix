{ lib, ... }:
{
  imports = [
    (import ./handheld.nix {
      name = "uconsole";
      panel = ./panel.lua;
      keyboard = ./keyboard.lua;
      shell = ./shell.jq;
      window = "875, 480";
      wideWindow = "900, 480";
      extraSetup = ''
        cat ${./bindings.lua} >> "$root/config/hypr/bindings.lua"
      '';
    })
  ];

  programs.uconsole-aio-panel.enable = lib.mkDefault false;
  programs.nixarchy.menu.extraEntries."trigger.hardware.uconsole" = {
    icon = "󰐻";
    label = "uConsole Accessories";
    description = "Power for internal USB, GPS, LoRa and RTL-SDR";
    action = "nixarchy-plugin uconsole.accessories";
    when = "command -v uconsole-aio";
  };

  home-manager.users.nixos = {
    programs.nixarchy.plugins."uconsole.accessories".src = builtins.path {
      path = ../pkgs/omarchy-uconsole-accessories;
      filter = path: _: baseNameOf path != "README.md";
    };
  };
}
