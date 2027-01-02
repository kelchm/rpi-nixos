{
  description = "Optional Omarchy handheld sessions on the rpi-nixos platform";

  inputs = {
    base.url = "path:..";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "base/nixpkgs";
    };
    nixarchy = {
      url = "github:olafkfreund/nixarchy/v4.6.1-3";
      inputs.nixpkgs.follows = "base/nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };

  # Nix reads this only from the flake being built, not from `base`.
  nixConfig = {
    extra-substituters = [ "https://nixos-raspberrypi.cachix.org" ];
    extra-trusted-substituters = [ "https://nixos-raspberrypi.cachix.org" ];
    extra-trusted-public-keys = [
      "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
    ];
  };

  outputs = { self, base, nixarchy, ... }:
    let
      inherit (base.inputs) nixpkgs nixos-raspberrypi;
      keyboardGuide = system: nixpkgs.legacyPackages.${system}.callPackage ../pkgs/omarchy-keyboard-guide { };
      boards = {
        hackberry-cm5 = ./hackberry;
        uconsole-cm5 = ./uconsole.nix;
      };
      # Preserve package precedence on existing cards and installed hosts.
      session = board: hostModules:
        [ (import ./omarchy.nix nixarchy) ] ++ hostModules ++ [ board ];
      mkHandheld = name: handheldUser: modules: nixos-raspberrypi.lib.nixosSystem {
        inherit nixpkgs;
        trustCaches = false;
        specialArgs = { inherit handheldUser; };
        modules = session boards."${name}-cm5" [
          (base.outPath + "/hosts/${name}-cm5")
          (import ./image.nix name)
        ] ++ modules;
      };
      hackberry = mkHandheld "hackberry" "nixos" [ ];
      spacefn = hackberry.extendModules { modules = [ ./hackberry/spacefn.nix ]; };
      uconsole = mkHandheld "uconsole" "nixos" [ ];
      # Existing uconsole-cm5 cards have the AIO V2. Keep that rebuild target.
      uconsoleAio = uconsole.extendModules {
        modules = [
          (base.outPath + "/hosts/uconsole-cm5/aio-v2.nix")
          { programs.uconsole-aio-panel.enable = nixpkgs.lib.mkDefault false; }
        ];
      };
    in {
      nixosModules = builtins.mapAttrs (_: board: { imports = session board [ ]; }) boards;

      lib.mkHackberryInstall = { user, luksUUID, firmwareUUID, spaceFN ? false, suspendPreview ? false, modules ? [ ] }:
        assert builtins.match "[a-z_][a-z0-9_-]*" user != null && user != "root";
        assert builtins.match "[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}" luksUUID != null;
        assert builtins.match "[A-F0-9]{4}-[A-F0-9]{4}" firmwareUUID != null;
        mkHandheld "hackberry" user ([
          (import ./installed.nix { inherit luksUUID firmwareUUID; })
        ] ++ nixpkgs.lib.optional spaceFN ./hackberry/spacefn.nix
          ++ nixpkgs.lib.optional suspendPreview ./hackberry/suspend.nix
          ++ modules);

      nixosConfigurations.hackberry-cm5 = hackberry;
      nixosConfigurations.hackberry-cm5-spacefn = spacefn;
      nixosConfigurations.uconsole-cm5 = uconsoleAio;
      nixosConfigurations.uconsole-cm5-stock = uconsole;
      packages.x86_64-linux.omarchy-keyboard-guide = keyboardGuide "x86_64-linux";
      packages.aarch64-linux = {
        omarchy-keyboard-guide = keyboardGuide "aarch64-linux";
        hackberry-cm5 = hackberry.config.system.build.sdImage;
        hackberry-cm5-system = hackberry.config.system.build.toplevel;
        uconsole-cm5 = uconsoleAio.config.system.build.sdImage;
        uconsole-cm5-system = uconsoleAio.config.system.build.toplevel;
        uconsole-cm5-stock = uconsole.config.system.build.sdImage;
        uconsole-cm5-stock-system = uconsole.config.system.build.toplevel;
      };
      checks.aarch64-linux = {
        platform = import ./check-platform.nix { inherit base; inherit (hackberry) pkgs; };
        uconsole-consumer = import ./check-consumer.nix { inherit base; desktop = self; name = "uconsole"; };
        uconsole-aio-consumer = import ./check-consumer.nix { inherit base; desktop = self; name = "uconsole"; aio = true; };
        hackberry-consumer = import ./check-consumer.nix { inherit base; desktop = self; name = "hackberry"; };
        hackberry-cm5-spacefn = import ./check.nix { inherit base; host = spacefn; name = "hackberry"; };
        hackberry-cm5 = import ./check.nix { inherit base; host = hackberry; name = "hackberry"; };
        uconsole-cm5 = import ./check.nix { inherit base; host = uconsoleAio; name = "uconsole"; aio = true; };
        uconsole-cm5-stock = import ./check.nix { inherit base; host = uconsole; name = "uconsole"; };
        hackberry-installed = import ./check-installed.nix {
          inherit hackberry;
          inherit (self.lib) mkHackberryInstall;
        };
        encrypted-login = import ./check-login.nix { host = spacefn; source = nixarchy.inputs.omarchy; };
        keyboard-guide =
          let
            plugin = host: host.config.home-manager.users.nixos.programs.nixarchy.plugins."handheld.keys".src;
            standalone = self.packages.aarch64-linux.omarchy-keyboard-guide;
          in hackberry.pkgs.runCommand "check-keyboard-guide" {
            nativeBuildInputs = [ hackberry.pkgs.jq hackberry.pkgs.python3 ];
          } ''
            bash ${nixarchy.inputs.omarchy}/bin/omarchy-plugin-validate ${standalone}
            bash ${./test-guide-install.sh} ${nixarchy.inputs.omarchy} ${../pkgs/omarchy-keyboard-guide} ${standalone}
            ${hackberry.pkgs.python3}/bin/python3 -I ${./test-keyboard-guide.py} \
              ${plugin hackberry} ${plugin spacefn} ${standalone}
            touch "$out"
          '';
        uconsole-accessories = uconsole.pkgs.runCommand "check-uconsole-accessories" {
          nativeBuildInputs = [ uconsole.pkgs.quickjs ];
        } ''
          cat ${../pkgs/omarchy-uconsole-accessories/Model.js} ${./test-accessories.js} > check.js
          qjs check.js
          touch "$out"
        '';
      };
    };
}
