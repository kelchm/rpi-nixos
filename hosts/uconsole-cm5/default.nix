{ config, lib, modulesPath, options, pkgs, nixos-raspberrypi, ... }:
{
  imports = [
    nixos-raspberrypi.nixosModules.raspberry-pi-5.base
    nixos-raspberrypi.nixosModules.raspberry-pi-5.wireless
    nixos-raspberrypi.nixosModules.sd-image
    (modulesPath + "/profiles/minimal.nix")
    ../../modules/hardware/platform.nix
    ../../modules/hardware/uconsole-cm5
    ./first-boot.nix
  ];

  networking.hostName = "uconsole-cm5";
  hardware.uconsole.audio.enable = true;
  networking.networkmanager.enable = true;
  hardware.raspberry-pi.config.cm5.base-dt-params.ant2.enable = true;
  hardware.raspberry-pi.wireless.brcmfmac-options.enable = true;
  # Take precedence over the shared platform's hiPrio (-10) firmware.
  hardware.firmware = [ (lib.setPrio (-20) (pkgs.callPackage ./wireless-firmware.nix { })) ];

  system.stateVersion = "26.11";
  boot.consoleLogLevel = 4; # Keep driver messages out of the password prompt.
  boot.supportedFilesystems.zfs = lib.mkForce false;

  # Avoid collisions with an appliance card or an existing NVMe install.
  image.baseName = lib.mkForce
    ("nixos-uconsole-cm5" + lib.optionalString config.hardware.uconsole.aioV2.enable "-aio-v2");
  sdImage = {
    firmwarePartitionName = "UC_BOOT";
    rootVolumeLabel = "UC_ROOT";

    # The Nix closure has no xattrs to preserve. On SELinux builders fakeroot
    # can list the builder's security.selinux label but fail to read it.
    rootFilesystemImage = options.sdImage.rootFilesystemImage.default.overrideAttrs (old: {
      buildCommand = lib.replaceString "fakeroot mkfs.ext4"
        "fakeroot mkfs.ext4 -E no_copy_xattrs" old.buildCommand;
    });
  };

  console = {
    earlySetup = true;
    packages = [ pkgs.terminus_font ];
    font = "ter-v24n";
  };

  environment.systemPackages = with pkgs; [ brightnessctl iw ];
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  programs.nix-ld.enable = true;
}
