{ config, lib, pkgs, ... }:
let
  restart = ''RUN+="/run/current-system/systemd/bin/systemctl try-restart wpa_supplicant.service"'';
  inherit (config.networking) networkmanager wireless;
in
{
  # NetworkManager adds and removes Wi-Fi devices over D-Bus. The generic
  # NixOS hotplug rule also restarts the shared supplicant, disconnecting
  # the built-in radio whenever the USB adapter is switched on or off.
  options.services.udev.extraRules = lib.mkOption {
    apply = rules:
      if networkmanager.enable && wireless.dbusControlled && !wireless.autoDetectInterfaces
      then lib.replaceString restart (''DEVPATH!="*/usb*/*/net/*", '' + restart) rules
      else rules;
  };

  config = {
    hardware.uconsole.aioV2.enable = true;
    users.users.nixos.extraGroups = [ "uconsole-aio" ];
    # Start only on demand. There is no compositor running at boot.
    fonts.fontconfig.enable = true;
    fonts.packages = [ pkgs.adwaita-fonts pkgs.dejavu_fonts ];
    environment.systemPackages = [
      (pkgs.callPackage ../../pkgs/uconsole-aio-panel { withConsole = true; })
    ];
  };
}
