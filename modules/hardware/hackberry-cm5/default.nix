{ config, lib, pkgs, ... }:
let
  inherit (config.boot.kernelPackages) kernel;
  early = [ "vc4" "drm-rp1-dpi" "panel-simple" ];
  peripherals = [ "i2c-gpio" "edt-ft5x06" "max17040_battery" ];
  loader = config.boot.loader.raspberry-pi;
  overlay = pkgs.runCommand "hackberry-cm5-overlay" { nativeBuildInputs = [ pkgs.dtc ]; } ''
    mkdir -p "$out/overlays"
    dtc -@ -I dts -O dtb -o "$out/overlays/hackberry-cm5.dtbo" ${./hackberry-cm5.dts}
  '';
in {
  boot.loader.raspberry-pi.bootloader = lib.mkOverride 900 "kernel";
  assertions = [{
    assertion = loader.variant == "5" && loader.bootloader == "kernel" && loader.useGenerationDeviceTree;
    message = "Hackberry CM5 requires the Pi 5 base with per-generation device trees.";
  }];

  hardware.deviceTree.dtbSource = pkgs.symlinkJoin {
    name = "hackberry-cm5-dtbs";
    paths = [ "${kernel}/dtbs" overlay ];
    # The Pi initrd builder allows missing modules. Fail before publishing
    # a generation that would lose its display, touchscreen or fuel gauge.
    postBuild = ''
      modules=${kernel.modules}/lib/modules/${kernel.modDirVersion}
      for driver in ${lib.concatStringsSep " " (early ++ peripherals)}; do
        grep -Fq "/$driver.ko" "$modules/modules.order" "$modules/modules.builtin" || {
          echo "Hackberry CM5 kernel missing $driver" >&2
          exit 1
        }
      done
    '';
  };
  hardware.raspberry-pi.config = {
    all = {
      # RP1 UART0 and the 18-bit DPI bus both use GPIO 14 and 15.
      options.enable_uart.value = lib.mkForce 0;
      base-dt-params.audio.enable = false;
      dt-overlays.vc4-kms-v3d.enable = false;
    };
    cm5 = {
      base-dt-params.pciex1.enable = lib.mkDefault true;
      dt-overlays = {
        hackberry-cm5.enable = true;
        vc4-kms-v3d-pi5.enable = true;
      };
    };
  };

  boot.initrd.kernelModules = early;
  boot.initrd.availableKernelModules = peripherals;
}
