# Policy for this repository's SD cards and installed reference systems.
# Importing the desktop into another host must not apply any of it.
name:
{ config, lib, handheldUser, ... }:
let
  stock = name == "uconsole" && !config.hardware.uconsole.aioV2.enable;
  installed = config.programs.handheldLogin.enable;
in
{
  programs.nixarchy.user = handheldUser;
  # Without an explicit attribute, nixos-rebuild selects by hostname. Never
  # let a stock desktop resolve to the existing uconsole-cm5 AIO V2 target.
  networking.hostName = lib.mkIf stock (lib.mkOverride 90 "uconsole-cm5-stock");
  # The console host forces its image name at priority 50.
  image.baseName = lib.mkOverride 40
    "nixos-${name}-cm5${lib.optionalString stock "-stock"}-omarchy";
  sdImage.expandOnBoot = lib.mkIf installed false;
  systemd.services."${name}-password".enable = lib.mkIf installed false;
  boot.loader.raspberry-pi.configurationLimit = lib.mkDefault 6;

  # The greeter owns VT1. Keep a rescue login even if it fails to start.
  systemd.targets.getty.wants = [ "getty@tty2.service" ];
  services.displayManager.autoLogin.enable = lib.mkDefault false;

  # Desktop integrations must not expose extra inbound services on our images.
  networking.firewall.allowedTCPPorts = lib.mkForce config.services.openssh.ports;
  networking.firewall.allowedUDPPorts = lib.mkForce [ ];
  networking.networkmanager.wifi.powersave = null;
  networking.networkmanager.settings = lib.mkForce { };
}
