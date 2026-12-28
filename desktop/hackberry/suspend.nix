{ config, lib, pkgs, ... }:
let
  # Pin the preview pair independently of nixos-raspberrypi's latest alias.
  bundle = pkgs.linuxAndFirmware.v6_18_67;
  kernel = config.boot.kernelPackages.kernel;
in
{
  boot.kernelPackages = lib.mkForce bundle.linuxPackages_rpi5;
  boot.loader.raspberry-pi.firmwarePackage = bundle.raspberrypifw;

  # The BCM2712 preview supports deep sleep. Do not fall back to s2idle
  # or change the user's idle timers, power key or wake sources.
  systemd.sleep.settings.Sleep = {
    SuspendState = "mem";
    MemorySleepMode = "deep";
  };

  system.checks = [
    (pkgs.runCommand "check-hackberry-suspend-kernel" { } ''
      for option in SUSPEND PM_SLEEP ARM64_16K_PAGES RASPBERRYPI_FIRMWARE RTC_DRV_RPI; do
        grep -qx "CONFIG_$option=y" ${kernel.configfile} || {
          echo "Hackberry suspend requires CONFIG_$option=y" >&2
          exit 1
        }
      done
      touch "$out"
    '')
  ];
}
