{ lib, pkgs, nixos-raspberrypi, ... }:
let
  system = pkgs.stdenv.hostPlatform.system;
  platform = nixos-raspberrypi.legacyPackages.${system};
  cached = nixos-raspberrypi.packages.${system};

  # NixOS 26.11 reads kernel.buildDTBs and kernel.target directly instead of
  # stdenv.hostPlatform.linux-kernel. nvmd's v1.20261209.0 kernels were built
  # against 26.05 and omit those passthru attrs. Attach them without changing
  # the kernel derivation so cached store paths stay fixed until nvmd cuts a
  # tagged 26.11 release.
  addKernelMeta = k:
    k // {
      buildDTBs = k.buildDTBs or true;
      target = k.target or "Image";
      override = f: addKernelMeta (k.override f);
    };

  compatKernelPackages = lp:
    lp.extend (_: prev: {
      kernel = addKernelMeta prev.kernel;
    });
in
{
  # Board modules now select kernels and firmware from pkgs. Use nvmd's
  # published outputs so a host nixpkgs refresh keeps their cache paths fixed.
  boot.loader.raspberry-pi.ubootPackage = lib.mkDefault platform.ubootRaspberryPi_64bit;
  nixpkgs.overlays = lib.mkAfter [
    (_: _: {
      linuxPackages_rpi02 = compatKernelPackages cached.linuxPackages_rpi02;
      linuxPackages_rpi3 = compatKernelPackages cached.linuxPackages_rpi3;
      linuxPackages_rpi5 = compatKernelPackages cached.linuxPackages_rpi5;
      inherit (cached)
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
