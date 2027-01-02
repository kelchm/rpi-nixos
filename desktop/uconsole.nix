{ config, lib, handheldUser, ... }:
let
  aio = config.hardware.uconsole.aioV2.enable;
in
{
  imports = [
    (import ./handheld.nix {
      name = "uconsole";
      panel = ./panel.lua;
      keyboard = ./keyboard.lua;
      shell = ./shell.jq;
      shellArgs = [ "--argjson" "aioV2" (builtins.toJSON aio) ];
      window = "875, 480";
      wideWindow = "900, 480";
      extraSetup = lib.optionalString aio ''
        cat ${./bindings.lua} >> "$root/config/hypr/bindings.lua"
      '';
    })
  ];

  programs.nixarchy.menu.extraEntries."trigger.hardware.uconsole" = lib.mkIf aio {
    icon = "󰐻";
    label = "uConsole Accessories";
    description = "Power for internal USB, GPS, LoRa and RTL-SDR";
    action = "nixarchy-plugin uconsole.accessories";
    when = "command -v uconsole-aio";
  };

  home-manager.users.${handheldUser} = lib.mkIf aio {
    programs.nixarchy.plugins."uconsole.accessories".src = builtins.path {
      path = ../pkgs/omarchy-uconsole-accessories;
      filter = path: _: baseNameOf path != "README.md";
    };
  };
}
