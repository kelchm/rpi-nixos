{ config, lib, pkgs, ... }:
{
  imports = [
    (import ../handheld { name = "uconsole"; label = "UC"; })
    ../../modules/hardware/uconsole-cm5
  ];

  hardware.uconsole.audio.enable = true;
  environment.systemPackages = [ pkgs.brightnessctl ];
  image.baseName = lib.mkForce
    ("nixos-uconsole-cm5" + lib.optionalString config.hardware.uconsole.aioV2.enable "-aio-v2");
}
