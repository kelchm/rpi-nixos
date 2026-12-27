# Exercise the carrier against the pinned Pi source and cached base DTBs.
# This check must not compile the patched kernel on every appliance PR.
{ host }:
let
  inherit (host) config pkgs;
  inherit (pkgs) lib;
  kernel = pkgs.linuxPackages_rpi5.kernel;
  overlay = config.hardware.deviceTree.dtbSource.overlay;
  audio = config.systemd.services.uconsole-audio.serviceConfig;
  patches = builtins.filter (p: p.patch != null) config.boot.kernelPatches;
  ssh = config.services.openssh.settings;
  sshKeyFiles = config.systemd.services.sshd.unitConfig.ConditionFileNotEmpty or [ ];
  wifiCheck = import ./wireless-firmware.nix {
    inherit host;
    source = pkgs.callPackage ../../hosts/uconsole-cm5/wireless-firmware.nix { };
  };
in
assert lib.assertMsg
  (!(host.options ? sops) && config.services.getty.autologinUser == null
    && config.users.users.nixos.initialHashedPassword == "!"
    && config.users.users.root.initialHashedPassword == "!"
    && config.security.sudo.wheelNeedsPassword
    && lib.elem "getty@tty1.service" config.systemd.services.uconsole-password.before
    && lib.elem "sshd-keygen.service" config.systemd.services.uconsole-password.after
    && !ssh.PasswordAuthentication && !ssh.KbdInteractiveAuthentication
    && ssh.PermitRootLogin == "no")
  "The uConsole image must never inherit fleet credentials or enable password SSH.";
assert lib.assertMsg
  (builtins.sort builtins.lessThan sshKeyFiles == [
    "|/etc/ssh/authorized_keys.d/nixos"
    "|/home/nixos/.ssh/authorized_keys"
  ])
  "uConsole sshd must wait for either the declarative or local nixos public key file.";
assert lib.assertMsg
  (config.hardware.uconsole.audio.enable && audio.DynamicUser
    && !(lib.elem "gpio" config.users.users.nixos.extraGroups))
  "Keep the speaker controller isolated from the login account.";
pkgs.runCommand "check-uconsole-cm5" {
  nativeBuildInputs = [ pkgs.dtc pkgs.gnupatch pkgs.raspberrypi-utils pkgs.stdenv.cc ];
  configTxt = config.hardware.raspberry-pi.config-generated;
  rules = config.services.udev.extraRules;
} ''
  set -euo pipefail
  test -e ${wifiCheck}
  cp ${../../modules/hardware/uconsole-cm5/audio/amp.py} amp.py
  cp ${../../modules/hardware/uconsole-cm5/audio/test_amp.py} test_amp.py
  python=${lib.head (lib.splitString " " audio.ExecStart)}
  "$python" -I -c 'import gpiod, inotify_simple'
  "$python" -m unittest -v test_amp
  grep -F 'uconsole-audio.service' <<< "$rules"
  printf '%s\n' "$rules" > 99-local.rules
  ${config.systemd.package}/bin/udevadm verify --resolve-names=late --no-style 99-local.rules

  # Test the actual hunks, including the local change to the imported panel.
  for dir in drivers/gpu/drm/panel drivers/video/backlight; do
    mkdir -p "$dir"
    install -m 644 ${kernel.src}/"$dir"/{Kconfig,Makefile} "$dir/"
  done
  driver=drivers/power/supply/axp20x_battery.c
  install -Dm644 ${kernel.src}/"$driver" "$driver"
  ${lib.concatMapStringsSep "\n" (p: "patch -p1 --batch --forward --fuzz=0 < ${p.patch}") patches}
  test -s drivers/gpu/drm/panel/panel-cwu50.c
  test -s drivers/video/backlight/ocp8178_bl.c

  # Exercise the actual patched gauge reader with simulated register reads.
  grep -E '^#define AXP288_FG_(DES_CAP1|CC_MTR1|CC_CAP|OCV_CAP)_REG|^#define AXP20X_FG_RES' \
    ${kernel.src}/include/linux/mfd/axp20x.h > gauge.h
  grep -E '^#define (AXP22X_FG_VALID|AXP209_FG_PERCENT)' "$driver" >> gauge.h
  sed -n '/^static int axp20x_read_gauge(/,/^}/p' "$driver" >> gauge.h
  test "$(grep -c 'ret = axp20x_read_gauge(' "$driver")" = 2
  $CC -Wall -Wextra -Werror -I. ${./axp228-gauge.c} -o gauge-test
  ./gauge-test

  for line in os_prefix=nixos/default/ dtparam=ant2 dtparam=pciex1 \
      dtoverlay=clockworkpi-uconsole-cm5 dtoverlay=vc4-kms-v3d-pi5 dtoverlay=audremap-pi5 \
      dtparam=cma-384 dtoverlay=dwc2 dtparam=dr_mode=host; do
    grep -Fx "$line" <<< "$configTxt"
  done
  if grep -Ex 'dtparam=pciex1=off|dtparam=audio=on|dtoverlay=vc4-kms-v3d' <<< "$configTxt"; then exit 1; fi

  # Pi's merger handles __overrides__ such as dr_mode and cma-384.
  overlays=${kernel}/dtbs/overlays
  symbol() { fdtget merged.dtb /__symbols__ "$1"; }
  for tree in ${kernel}/dtbs/broadcom/bcm2712-rpi-cm5{,l}-cm{4,5}io.dtb; do
    echo "Checking $(basename "$tree")"
    dtmerge "$tree" base.dtb - ant2=on pciex1=on
    dtmerge base.dtb audio.dtb "$overlays/audremap-pi5.dtbo"
    dtmerge audio.dtb carrier.dtb ${overlay}/overlays/clockworkpi-uconsole-cm5.dtbo
    dtmerge carrier.dtb usb.dtb "$overlays/dwc2.dtbo" dr_mode=host
    dtmerge usb.dtb merged.dtb "$overlays/vc4-kms-v3d-pi5.dtbo" cma-384
    for node in dsi1 i2c0 pciex1 usb vc4 v3d; do
      test "$(fdtget merged.dtb "$(symbol "$node")" status)" = okay
    done
    test "$(fdtget merged.dtb "$(symbol usb)" dr_mode)" = host
    output=$(symbol rp1_audio_out)
    test "$(fdtget merged.dtb "$output" status)" = ok
    test "$(fdtget merged.dtb "$output" pinctrl-0)" = \
      "$(fdtget merged.dtb "$(symbol rp1_audio_out_12_13)" phandle)"
    test "$(fdtget merged.dtb /rp1_audio_out_simple_card@0 simple-audio-card,name)" = RP1-Audio-Out
    test "$(fdtget merged.dtb "$(symbol cma)" size)" = "$((384 * 1024 * 1024))"
    fdtget -p merged.dtb "$(symbol ant2)" | grep -Fx output-high
    panel=$(symbol dsi1)/panel@0
    bus=$(symbol i2c0)
    test "$(fdtget merged.dtb "$panel" compatible)" = cw,cwu50
    test "$(fdtget merged.dtb "$panel" backlight)" = "$(fdtget merged.dtb /backlight@0 phandle)"
    test "$(fdtget merged.dtb /backlight@0 compatible)" = ocp8178-backlight
    test "$(fdtget merged.dtb "$bus" pinctrl-0)" = \
      "$(fdtget merged.dtb "$(symbol rp1_i2c0_0_1)" phandle)"
    fdtget merged.dtb "$bus/pmic@34" compatible | grep -Fw x-powers,axp228
    fdtget merged.dtb "$bus/pmic@34" compatible | grep -Fw x-powers,axp223
    battery="$bus/pmic@34/battery-power-supply"
    test "$(fdtget merged.dtb "$battery" compatible)" = x-powers,axp221-battery-power-supply
    if fdtget -p merged.dtb "$battery" | grep -Fx monitored-battery; then
      echo "Unexpected battery profile would program charging limits" >&2
      exit 1
    fi
  done
  touch "$out"
''
