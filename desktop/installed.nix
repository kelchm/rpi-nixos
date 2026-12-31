{ luksUUID, firmwareUUID }:
{ config, lib, ... }:
let
  user = config.programs.nixarchy.user;
in
{
  # Reuse the handheld's Pi generation builder and DT. This profile is for
  # nixos-install only. The outer LUKS and firmware IDs come from the owner.
  programs.handheldLogin.enable = true;
  programs.nixarchy.flake = "/home/${user}/nixos";
  users.users.${user}.uid = 1000;

  # Ask for the disk password on Nixarchy's boot screen. Plymouth would drop to
  # text here because the Pi base also enables a serial console.
  programs.nixarchy.bootSplash = "defer";
  boot.kernelParams = [ "plymouth.ignore-serial-consoles" ];

  boot.initrd.luks.devices.hb-root.device = "/dev/disk/by-uuid/${luksUUID}";
  boot.initrd.availableKernelModules = [ "nvme" "dwc2" "usbhid" "hid-generic" ];
  fileSystems."/" = {
    device = lib.mkForce "/dev/mapper/hb-root";
    fsType = "ext4";
  };
  fileSystems."/boot/firmware" = {
    device = lib.mkForce "/dev/disk/by-uuid/${firmwareUUID}";
    # Keep bootloader updates off the underlying root mount if the FAT
    # partition is absent.
    options = lib.mkOverride 40 [ "noatime" "umask=0077" ];
  };
}
