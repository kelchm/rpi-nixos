{ lib, pkgs, ... }:
let
  # Pin just the two missing drivers. The Pi 6.18 kernel already provides
  # RP1 DSI and the AXP20x MFD, regulator, power and input drivers.
  rev = "f02371eafaa3f08453b925ec88747c2aeedb43a8";
  driver = name: hash: {
    inherit name;
    patch = pkgs.fetchurl {
      url = "https://raw.githubusercontent.com/broke/nixos-uconsole/${rev}/modules/patches/${name}";
      inherit hash;
    };
  };
in
{
  boot.kernelPatches = [
    (driver "0002-panel.patch" "sha256-aG9nbyP/jKuh9yybrc1S5yfSmuH8v2g4tdQ+AT7vsbc=")
    (driver "0004-backlight.patch" "sha256-mSSqjLiY0XvxS25D5CWL44uMxhipD9Rf12GAnuPkWFI=")
    {
      name = "uconsole-axp228-gauge";
      patch = ./axp228-gauge.patch;
    }
    {
      name = "uconsole-cm5-display";
      patch = ./panel-id.patch;
      structuredExtraConfig = with lib.kernel; {
        DRM_PANEL_CWU50 = module;
        BACKLIGHT_OCP8178 = module;
      };
    }
  ];
}
