{ hackberry, mkHackberryInstall }:
let
  luksUUID = "aaaa1111-bbbb-2222-cccc-3333dddd4444";
  firmwareUUID = "DEAD-BEEF";
  args = {
    inherit luksUUID firmwareUUID;
    user = "operator";
    spaceFN = true;
    modules = [ ({ lib, ... }: { networking.hostName = lib.mkForce "test-handheld"; }) ];
  };
  installed = mkHackberryInstall args;
  preview = (mkHackberryInstall (args // { suspendPreview = true; })).config;
  inherit (installed) config pkgs;
  inherit (pkgs) lib;
  login = config.services.displayManager;
  owner = config.home-manager.users.operator;
in
assert config.networking.hostName == "test-handheld";
assert config.boot.initrd.luks.devices.hb-root.device == "/dev/disk/by-uuid/${luksUUID}";
assert config.fileSystems."/".device == "/dev/mapper/hb-root";
assert config.boot.plymouth.enable && config.boot.plymouth.theme == "omarchy";
assert lib.elem "plymouth.ignore-serial-consoles" config.boot.kernelParams;
assert lib.hasInfix "DeviceScale=1" config.boot.plymouth.extraConfig;
assert !hackberry.config.boot.plymouth.enable;
assert config.fileSystems."/boot/firmware".device == "/dev/disk/by-uuid/${firmwareUUID}";
assert !(lib.elem "noauto" config.fileSystems."/boot/firmware".options);
assert config.boot.kernelPackages.kernel.drvPath == hackberry.config.boot.kernelPackages.kernel.drvPath;
assert preview.boot.kernelPackages.kernel.version == pkgs.linuxAndFirmware.v6_18_67.linux_rpi5.version;
assert preview.boot.loader.raspberry-pi.firmwarePackage.drvPath == pkgs.linuxAndFirmware.v6_18_67.raspberrypifw.drvPath;
assert preview.systemd.sleep.settings.Sleep.MemorySleepMode == "deep";
assert preview.systemd.sleep.settings.Sleep.SuspendState == "mem";
assert builtins.seq preview.system.build.toplevel.drvPath true;
assert !config.sdImage.expandOnBoot && !config.systemd.services.hackberry-password.enable;
assert config.programs.handheldLogin.enable && login.autoLogin.user == "operator";
assert config.users.users.operator.uid == 1000 && !(config.users.users ? nixos);
assert config.services.openssh.settings.AllowUsers == [ "operator" ];
assert config.programs.nixarchy.flake == "/home/operator/nixos";
assert owner.programs.nixarchy.plugins ? "handheld.keys";
assert lib.hasInfix "user = operator" config.security.pam.services.sddm-autologin.text;
assert builtins.seq config.system.build.toplevel.drvPath true;
pkgs.runCommand "check-hackberry-installed" { } "touch $out"
