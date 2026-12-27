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

  outputs = { base, nixarchy, ... }:
    let
      inherit (base.inputs) nixpkgs nixos-raspberrypi;
      uconsole = nixos-raspberrypi.lib.nixosSystem {
        inherit nixpkgs;
        trustCaches = false;
        specialArgs = { inherit nixarchy; };
        modules = [
          (base.outPath + "/hosts/uconsole-cm5")
          (base.outPath + "/hosts/uconsole-cm5/aio-v2.nix")
          ./omarchy.nix
          ./uconsole.nix
        ];
      };
    in {
      nixosConfigurations.uconsole-cm5 = uconsole;
      packages.aarch64-linux = {
        uconsole-cm5 = uconsole.config.system.build.sdImage;
        uconsole-cm5-system = uconsole.config.system.build.toplevel;
      };
      checks.aarch64-linux = {
        uconsole-cm5 = import ./check.nix { inherit base uconsole; };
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
