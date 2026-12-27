{ base, host }:
let
  inherit (host) config pkgs;
  inherit (pkgs) lib;
  kernel = pkgs.linuxPackages_rpi5.kernel;
  inherit (config.hardware.deviceTree.dtbSource) overlay aioOverlay;
in
assert lib.assertMsg
  (!base.config.hardware.uconsole.aioV2.enable
    && config.programs.uconsole-aio-panel.enable
    && !(base.config.hardware.deviceTree.dtbSource ? aioOverlay)
    && !(base.config.users.groups ? uconsole-aio)
    && config.boot.kernelPackages.kernel.drvPath == base.config.boot.kernelPackages.kernel.drvPath
    && lib.elem "uconsole-aio" config.users.users.nixos.extraGroups
    && !lib.elem "gpio" config.users.users.nixos.extraGroups
    && lib.elem "rtc-pcf85063" config.boot.initrd.kernelModules
    && lib.elem "userspace-consumer" config.boot.kernelModules)
  "AIO V2 must be optional, use the carrier kernel and avoid granting general GPIO access.";
pkgs.runCommand "check-uconsole-aio-v2" {
  nativeBuildInputs = [ pkgs.dtc pkgs.raspberrypi-utils pkgs.python3 ];
  configTxt = config.hardware.raspberry-pi.config-generated;
  rules = config.services.udev.extraRules;
} ''
  set -euo pipefail
  grep -Fx 'dtparam=rtc=off' <<< "$configTxt"
  grep -Fx 'dtoverlay=hackergadgets-aio-v2' <<< "$configTxt"
  grep -F 'DEVPATH!="*/usb*/*/net/*", RUN+="/run/current-system/systemd/bin/systemctl try-restart wpa_supplicant.service"' <<< "$rules"
  grep -F 'DRIVER=="reg-userspace-consumer"' <<< "$rules"
  grep -F 'chgrp uconsole-aio /sys%p/state' <<< "$rules"
  grep -F 'chmod 0664 /sys%p/state' <<< "$rules"
  printf '%s\n' "$rules" > 99-local.rules
  ${config.systemd.package}/bin/udevadm verify --resolve-names=late --no-style 99-local.rules
  cp ${../../modules/hardware/uconsole-cm5/aio-v2/aio.py} aio.py
  cp ${../../modules/hardware/uconsole-cm5/aio-v2/test_aio.py} test_aio.py
  python3 -m unittest -v test_aio

  symbol() { fdtget merged.dtb /__symbols__ "$1"; }
  phandle() { fdtget merged.dtb "$1" phandle; }
  for tree in ${kernel}/dtbs/broadcom/bcm2712-rpi-cm5{,l}-cm{4,5}io.dtb; do
    echo "Testing $(basename "$tree")"
    dtmerge "$tree" base.dtb - ant2=on pciex1=on rtc=off
    dtmerge base.dtb audio.dtb ${kernel}/dtbs/overlays/audremap-pi5.dtbo
    dtmerge audio.dtb carrier.dtb ${overlay}/overlays/clockworkpi-uconsole-cm5.dtbo
    dtmerge carrier.dtb usb.dtb ${kernel}/dtbs/overlays/dwc2.dtbo dr_mode=host
    dtmerge usb.dtb aio.dtb ${aioOverlay}/overlays/hackergadgets-aio-v2.dtbo
    dtmerge aio.dtb merged.dtb ${kernel}/dtbs/overlays/vc4-kms-v3d-pi5.dtbo cma-384
    test "$(fdtget merged.dtb "$(symbol rpi_rtc)" status)" = disabled
    test "$(fdtget merged.dtb "$(symbol rp1_audio_out)" pinctrl-0)" = \
      "$(phandle "$(symbol rp1_audio_out_12_13)")"
    rtc=$(symbol rp1_i2c6)
    test "$(fdtget merged.dtb "$rtc" status)" = okay
    test "$(fdtget merged.dtb "$rtc" pinctrl-0)" = "$(phandle "$(symbol rp1_i2c6_38_39)")"
    test "$(fdtget merged.dtb "$rtc/rtc@51" compatible)" = nxp,pcf85063a
    test "$(fdtget merged.dtb "$rtc/rtc@51" reg)" = 81
    test "$(fdtget merged.dtb "$(symbol i2c0)" pinctrl-0)" = "$(phandle "$(symbol rp1_i2c0_0_1)")"
    fdtget merged.dtb "$(symbol i2c0)/pmic@34" compatible | grep -Fw x-powers,axp223
    test "$(fdtget merged.dtb "$(symbol dsi1)/panel@0" compatible)" = cw,cwu50

    for entry in usb:23 gps:27 lora:16 sdr:7; do
      name="''${entry%:*}"
      pin="''${entry#*:}"
      output="/uconsole-aio-$name"
      rail="/regulator-aio-$name"
      test "$(fdtget merged.dtb "$output" compatible)" = regulator-output
      test "$(fdtget merged.dtb "$output" vout-supply)" = "$(phandle "$rail")"
      test "$(fdtget merged.dtb "$rail" compatible)" = regulator-fixed
      test "$(fdtget merged.dtb "$rail" gpio)" = "$(phandle "$(symbol rp1_gpio)") $pin 0"
      props=$(fdtget -p merged.dtb "$rail")
      grep -Fxq enable-active-high <<< "$props"
      if grep -Eq '^regulator-(boot-on|always-on)$' <<< "$props"; then exit 1; fi
    done
  done
  touch "$out"
''
