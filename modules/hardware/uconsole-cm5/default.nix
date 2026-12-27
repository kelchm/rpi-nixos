{ config, lib, pkgs, ... }:
let
  inherit (config.boot.kernelPackages) kernel;
  overlay = pkgs.callPackage ./overlay.nix { inherit kernel; };
  aio = config.hardware.uconsole.aioV2.enable;
  aioOverlay = pkgs.callPackage ./aio-v2/overlay.nix { };
  drivers = earlyDrivers ++ [ "axp20x_adc" "axp20x_battery" "axp20x_ac_power" "axp20x-pek" ]
    ++ lib.optionals config.hardware.uconsole.audio.enable [
      "rp1_aout" "snd-soc-simple-card" "snd-soc-spdif-tx"
    ]
    ++ lib.optionals aio [ "fixed" "userspace-consumer" "rtc-pcf85063" ];
  bootloader = config.boot.loader.raspberry-pi;

  # The PMIC supplies both panel regulators. Bring the bus and display
  # up in the initrd so the local console can show early boot prompts.
  earlyDrivers = [
    "i2c-designware-platform"
    "axp20x-i2c"
    "axp20x-regulator"
    "ocp8178_bl"
    "panel-cwu50"
    "drm-rp1-dsi"
    "vc4"
  ];
in
{
  imports = [ ./kernel.nix ./audio ./aio-v2 ];

  # Only the generational installer copies the kernel's broadcom/*.dtb
  # alongside its overlays. Prefer it over the Pi 5 base's legacy default.
  boot.loader.raspberry-pi.bootloader = lib.mkOverride 900 "kernel";
  assertions = [
    {
      assertion = bootloader.variant == "5" && bootloader.bootloader == "kernel"
        && bootloader.useGenerationDeviceTree;
      message = "uConsole CM5 needs the Pi 5 base, kernel bootloader and generation device trees.";
    }
  ];

  hardware.deviceTree.dtbSource = pkgs.symlinkJoin {
    name = "uconsole-cm5-dtbs";
    paths = [ "${kernel}/dtbs" overlay ] ++ lib.optional aio aioOverlay;
    passthru = { inherit overlay; } // lib.optionalAttrs aio { inherit aioOverlay; };

    # nvmd tolerates missing initrd modules. Reject a custom or updated
    # kernel that drops the display, PMIC or battery drivers.
    postBuild = ''
      tree=${kernel.modules}/lib/modules/${kernel.modDirVersion}
      for driver in ${lib.concatStringsSep " " drivers}; do
        if ! grep -Fq "/$driver.ko" "$tree/modules.order" "$tree/modules.builtin"; then
          echo "uConsole CM5 kernel missing $driver" >&2
          exit 1
        fi
      done
    '';
  };

  boot.initrd.kernelModules = earlyDrivers;
  boot.kernelParams = [ "fbcon=rotate:1" ];

  hardware.raspberry-pi.config = {
    all = {
      # CM5 has no legacy "audio" parameter and needs the Pi 5 KMS overlay.
      base-dt-params.audio.enable = false;
      dt-overlays.vc4-kms-v3d.enable = false;
    };
    cm5 = {
      options.ignore_lcd = { enable = true; value = true; };
      base-dt-params.pciex1.enable = lib.mkDefault true;
      dt-overlays = {
        clockworkpi-uconsole-cm5.enable = true;
        vc4-kms-v3d-pi5 = {
          enable = true;
          params.cma-384.enable = lib.mkDefault true;
        };
      };
    };
  };
}
