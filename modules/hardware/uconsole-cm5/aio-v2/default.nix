{ config, lib, pkgs, ... }:
let
  cfg = config.hardware.uconsole.aioV2;
in
{
  options.hardware.uconsole.aioV2.enable = lib.mkEnableOption
    "HackerGadgets AIO V2 power switches and external PCF85063A clock on the uConsole CM5";

  config = lib.mkIf cfg.enable {
    hardware.raspberry-pi.config.cm5 = {
      base-dt-params.rtc = { enable = true; value = "off"; };
      dt-overlays.hackergadgets-aio-v2.enable = true;
    };
    boot.initrd.kernelModules = [ "rtc-pcf85063" ];
    boot.kernelModules = [ "userspace-consumer" ];

    # Grant access to these four sysfs attributes only. GROUP/MODE alone
    # would affect a device node, not the attributes of a platform driver.
    users.groups.uconsole-aio = { };
    services.udev.extraRules = ''
      ACTION=="add|bind|change", SUBSYSTEM=="platform", DRIVER=="reg-userspace-consumer", \
        KERNEL=="uconsole-aio-usb|uconsole-aio-gps|uconsole-aio-lora|uconsole-aio-sdr", TEST=="state", \
        RUN+="${pkgs.coreutils}/bin/chgrp uconsole-aio /sys%p/state", \
        RUN+="${pkgs.coreutils}/bin/chmod 0664 /sys%p/state"
    '';

    environment.systemPackages = [
      (pkgs.writeShellScriptBin "uconsole-aio" ''
        exec ${pkgs.python3.interpreter} -I ${./aio.py} "$@"
      '')
    ];
  };
}
