# Compose the public modules without hosts/, the SD image builder or our
# specialArgs. Exercise both an accessory and a disabled per-device default.
{ base, desktop, name, aio ? false }:
let
  inherit (base.inputs) nixpkgs nixos-raspberrypi;
  inherit (nixpkgs) lib;
  uconsole = name == "uconsole";
  board = "${name}-cm5";
  carrier = (import (base.outPath + "/modules/hardware/${board}/flake.nix")).outputs { self = { }; };
  host = nixos-raspberrypi.lib.nixosSystem {
    inherit nixpkgs;
    trustCaches = false;
    modules = [
      nixos-raspberrypi.nixosModules.raspberry-pi-5.base
      carrier.nixosModules.${board}
      desktop.nixosModules.${board}
      {
        system.stateVersion = "26.11";
        networking.hostName = "test-desktop";
        fileSystems."/" = { device = "/dev/disk/by-label/TEST_ROOT"; fsType = "ext4"; };
        fileSystems."/boot/firmware" = { device = "/dev/disk/by-label/TEST_BOOT"; fsType = "vfat"; };
        users.users.operator.isNormalUser = true;
        programs.nixarchy.user = "operator";
        home-manager.users.operator.home.stateVersion = "26.05";
        networking.firewall.allowedTCPPorts = [ 8080 ];
        networking.networkmanager.settings.connectivity.enabled = false;
      }
    ] ++ lib.optional aio {
        hardware.uconsole.aioV2.enable = true;
        users.users.operator.extraGroups = [ "uconsole-aio" ];
      } ++ lib.optional (!uconsole) { programs.handheldKeys.enable = false; };
  };
  inherit (host) config pkgs;
  owner = config.home-manager.users.operator;
in
assert builtins.seq config.system.build.toplevel.drvPath true;
assert config.networking.hostName == "test-desktop";
assert config.fileSystems."/".device == "/dev/disk/by-label/TEST_ROOT";
assert config.fileSystems."/boot/firmware".device == "/dev/disk/by-label/TEST_BOOT";
assert !(host.options ? sdImage) && !(config.systemd.services ? "${name}-password");
assert !(config.users.users ? nixos) && !(config.home-manager.users ? nixos);
assert !config.services.openssh.enable && !config.programs.handheldLogin.enable;
assert lib.elem 8080 config.networking.firewall.allowedTCPPorts;
assert !config.networking.networkmanager.settings.connectivity.enabled;
assert config.programs.nixarchy.greeterThemeUser == "operator";
assert lib.elem "home-manager-operator.service" config.systemd.services.greetd.after;
assert owner.home.stateVersion == "26.05";
assert owner.programs.nixarchy.package.outPath == config.programs.nixarchy.package.outPath;
assert (owner.programs.nixarchy.plugins ? "uconsole.accessories") == aio;
assert (config.hardware.uconsole.aioV2.enable or false) == aio;
assert !(owner.programs.nixarchy.plugins ? "handheld.keys");
assert !uconsole || !config.hardware.uconsole.audio.enable;
pkgs.runCommand "check-${board}${lib.optionalString aio "-aio"}-desktop-consumer" { } "touch $out"
