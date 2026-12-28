{ lib, nixos-raspberrypi, ... }:
{
  imports = [
    (import ../handheld { name = "hackberry"; label = "HB"; })
    nixos-raspberrypi.nixosModules.raspberry-pi-5.bluetooth
    ../../modules/hardware/hackberry-cm5
  ];

  image.baseName = lib.mkForce "nixos-hackberry-cm5";
}
