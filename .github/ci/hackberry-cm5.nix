{ host }:
let
  inherit (host) pkgs config;
  inherit (pkgs) lib;
  kernel = pkgs.linuxPackages_rpi5.kernel;
  dtbs = config.hardware.deviceTree.dtbSource;
  ssh = config.services.openssh.settings;
  setup = config.systemd.services.hackberry-password;
  wifi = import ./wireless-firmware.nix {
    inherit host;
    source = pkgs.callPackage ../../hosts/handheld/wireless-firmware.nix { };
  };
in
assert lib.assertMsg
  (config.boot.kernelPackages.kernel.drvPath == kernel.drvPath
    && config.sdImage.rootVolumeLabel == "HB_ROOT"
    && config.sdImage.firmwarePartitionName == "HB_BOOT"
    && lib.all (m: lib.elem m config.boot.initrd.kernelModules) [ "drm-rp1-dpi" "vc4" "panel-simple" ])
  "Hackberry must keep the cached Pi kernel, independent labels and early DPI display.";
assert lib.assertMsg
  (!(host.options ? sops) && config.services.getty.autologinUser == null
    && config.users.users.nixos.initialHashedPassword == "!"
    && config.security.sudo.wheelNeedsPassword && ssh.PermitRootLogin == "no"
    && !ssh.PasswordAuthentication && !ssh.KbdInteractiveAuthentication
    && setup.unitConfig.ConditionPathExists == "!/var/lib/hackberry/password-set"
    && lib.hasInfix "touch /var/lib/hackberry/password-set" setup.script
    && lib.elem "getty@tty1.service" setup.before)
  "Hackberry must prompt once locally and never accept SSH passwords or fleet credentials.";
pkgs.runCommand "check-hackberry-cm5" {
  nativeBuildInputs = [ pkgs.dtc pkgs.raspberrypi-utils ];
  configTxt = config.hardware.raspberry-pi.config-generated;
} ''
  set -euo pipefail
  test -e ${wifi}
  for line in enable_uart=0 dtparam=krnbt=on os_prefix=nixos/default/ dtparam=ant2 dtparam=pciex1 dtoverlay=dwc2 \
      dtparam=dr_mode=host dtoverlay=hackberry-cm5 dtoverlay=vc4-kms-v3d-pi5; do
    grep -Fx "$line" <<< "$configTxt"
  done
  if grep -E 'uconsole|hyperpixel|enable_uart=1|dtoverlay=vc4-kms-v3d$' <<< "$configTxt"; then exit 1; fi
  overlays=${dtbs}/overlays
  get() { fdtget merged.dtb "$@"; }
  for tree in ${dtbs}/broadcom/bcm2712-rpi-cm5{,l}-cm{4,5}io.dtb; do
    echo "Checking $(basename "$tree")"
    dtmerge "$tree" base.dtb - ant2=on pciex1=on krnbt=on
    dtmerge base.dtb usb.dtb "$overlays/dwc2.dtbo" dr_mode=host
    dtmerge usb.dtb carrier.dtb "$overlays/hackberry-cm5.dtbo"
    dtmerge carrier.dtb merged.dtb "$overlays/vc4-kms-v3d-pi5.dtbo"
    for sym in dpi usb vc4 v3d pciex1; do
      test "$(get "$(get /__symbols__ "$sym")" status)" = okay
    done
    test "$(get "$(get /__symbols__ usb)" dr_mode)" = host
    test "$(get "$(get /__symbols__ uart0)" status)" = disabled
    dpi=$(get /__symbols__ dpi)/port/endpoint
    test "$(get "$dpi" remote-endpoint)" = "$(get /panel/port/endpoint phandle)"
    test "$(get /panel/port/endpoint remote-endpoint)" = "$(get "$dpi" phandle)"
    test "$(get /panel/panel-timing clock-frequency)" = 36832000
    touch=/i2c-gpio/touchscreen@48
    for axis in hactive vactive; do test "$(get /panel/panel-timing "$axis")" = 720; done
    test "$(get "$touch" interrupts)" = "27 2"
    test "$(get "$touch" compatible)" = edt,edt-ft5406
    test "$(get /i2c-gpio/fuel-gauge@36 compatible)" = maxim,max17048
  done
  touch "$out"
''
