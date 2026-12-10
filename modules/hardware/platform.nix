{ lib, pkgs, nixos-raspberrypi, ... }:
let
  system = pkgs.stdenv.hostPlatform.system;
  platform = nixos-raspberrypi.legacyPackages.${system};
  cached = nixos-raspberrypi.packages.${system};
in
{
  # Board modules now select kernels and firmware from pkgs. Use nvmd's
  # published outputs so a host nixpkgs refresh keeps their cache paths fixed.
  boot.loader.raspberry-pi.ubootPackage = lib.mkDefault platform.ubootRaspberryPi_64bit;
  nixpkgs.overlays = lib.mkAfter [
    (_: _: {
      inherit (cached)
        linuxPackages_rpi02
        linuxPackages_rpi3
        linuxPackages_rpi5
        raspberrypifw
        raspberrypiWirelessFirmware
        ;
    })
  ];

  # Prefer these files over overlapping generic firmware. mkBefore makes hiPrio
  # stick: buildEnv keeps the first entry's priority when all-firmware.nix lists
  # the same package. CI checks the contents of the resulting tree.
  hardware.firmware = lib.mkBefore [ (lib.hiPrio cached.raspberrypiWirelessFirmware) ];
}
