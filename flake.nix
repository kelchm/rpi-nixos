{
  description = "NixOS configurations for Raspberry Pi devices";

  inputs = {
    # Host userspace follows this stable channel independently of Pi releases.
    # nvmd keeps its own nixpkgs input for cached kernel/firmware packages;
    # do not make that input follow this one.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Shared Pi platform for the appliances and handheld images.
    # Pin to a tagged release, NEVER track main/develop.
    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi/v1.20261209.0";

    # Sources for pkgs/, pinned to release tags. Dependabot moves a tag and
    # relocks, and each package takes its version from its tag.
    shairport-sync = { url = "github:mikebrady/shairport-sync/5.8.2"; flake = false; };
    nqptp = { url = "github:mikebrady/nqptp/1.2.9"; flake = false; };
    piaware = { url = "github:flightaware/piaware/v11.1"; flake = false; };
    tcllauncher = { url = "github:flightaware/tcllauncher/v1.10"; flake = false; };
    mlat-client = { url = "github:mutability/mlat-client/v0.2.13"; flake = false; };
    fluent-bit = { url = "github:fluent/fluent-bit/v5.2.1"; flake = false; };

    # Ritornel, pinned to one commit by hand. A satellite and its hub must
    # speak the same contract version or they refuse each other, so this
    # moves only with the hub. A commit in the URL keeps lock maintenance from
    # moving it, and Dependabot isn't allowed to.
    ritornel = { url = "github:ritornel/ritornel/63a6c6c5e04122b6f777fb77349098e0865c2031"; flake = false; };
    # The Rust that Ritornel's rust-toolchain.toml names, usually newer than
    # nixpkgs' rustc. Lock maintenance refreshes it; a pinned toolchain
    # version builds the same either way.
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  nixConfig = {
    extra-substituters = [
      "https://nixos-raspberrypi.cachix.org"
    ];
    extra-trusted-substituters = [
      "https://nixos-raspberrypi.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
    ];
  };
  # NOTE: this nixConfig only blesses substituters at the EVALUATOR (your Mac's
  # nix CLI). For aarch64-linux builds dispatched to the linux-builder VM, the
  # VM's nix-daemon needs the substituter in ITS nix.conf — set via
  # nix-darwin's `nix.linux-builder.config.nix.settings.extra-substituters`.
  # Without that, the VM rebuilds Pi kernels from source even when nvmd has
  # them cached (~4-hour kernel rebuild).

  outputs = { self, nixpkgs, sops-nix, nixos-raspberrypi, rust-overlay, ... }@inputs:
    let
      # The pkgs/ sources as { src, version }, with the version read from the
      # locked tag so the two can't drift apart.
      lock = builtins.fromJSON (builtins.readFile ./flake.lock);
      sources = nixpkgs.lib.genAttrs
        [ "shairport-sync" "nqptp" "piaware" "tcllauncher" "mlat-client" "fluent-bit" ]
        (name: {
          src = inputs.${name};
          version = nixpkgs.lib.removePrefix "v"
            lock.nodes.${lock.nodes.${lock.root}.inputs.${name}}.original.ref;
        }) // {
          # Pinned to a commit; set `tag` when that commit is a release tag
          # (e.g. "v0.1.0") so Nix and Ritornel's build script report the
          # release version rather than a +dev.<sha> build.
          ritornel =
            let
              tag = null;
            in
            {
              src = inputs.ritornel;
              rev = inputs.ritornel.rev;
              inherit tag;
              version =
                if tag != null
                then nixpkgs.lib.removePrefix "v" tag
                else "0-unstable-${builtins.substring 0 8 inputs.ritornel.lastModifiedDate}";
            };
        };

      # Use our nixpkgs for host userspace. The platform module selects the
      # kernel and firmware outputs built with nvmd's own nixpkgs.
      mkHost = { hostName, modules }:
        nixos-raspberrypi.lib.nixosSystem {
          inherit nixpkgs;
          specialArgs = { inherit nixos-raspberrypi sources rust-overlay; };
          modules = [
            sops-nix.nixosModules.sops
            ./modules/common.nix
            ./modules/hardware/platform.nix
            ./modules/users.nix
            ./modules/ssh.nix
            { networking.hostName = hostName; }
          ] ++ modules;
        };

      # Standalone images, outside the appliance fleet and its shared key.
      hackberry = nixos-raspberrypi.lib.nixosSystem {
        inherit nixpkgs;
        trustCaches = false;
        modules = [ ./hosts/hackberry-cm5 ];
      };
      uconsole = nixos-raspberrypi.lib.nixosSystem {
        inherit nixpkgs;
        trustCaches = false;
        modules = [ ./hosts/uconsole-cm5 ];
      };
      uconsoleAio = uconsole.extendModules { modules = [ ./hosts/uconsole-cm5/aio-v2.nix ]; };
    in {
      packages.aarch64-linux = {
        hackberry-cm5-kernel = hackberry.config.boot.kernelPackages.kernel;
        hackberry-cm5 = hackberry.config.system.build.sdImage;
        uconsole-cm5-kernel = uconsole.config.boot.kernelPackages.kernel;
        uconsole-cm5 = uconsole.config.system.build.sdImage;
        uconsole-cm5-aio-v2 = uconsoleAio.config.system.build.sdImage;
        uconsole-cm5-aio-v2-system = uconsoleAio.config.system.build.toplevel;
        uconsole-aio = uconsole.pkgs.callPackage ./modules/hardware/uconsole-cm5/aio-v2/package.nix { };
        uconsole-aio-panel = uconsole.pkgs.callPackage ./pkgs/uconsole-aio-panel { };
      };

      nixosConfigurations = {
        streamer-basement-workbench = mkHost {
          hostName = "streamer-basement-workbench";
          modules = [ ./hosts/streamer-basement-workbench ];
        };
        ups-compute-rack = mkHost {
          hostName = "ups-compute-rack";
          modules = [ ./hosts/ups-compute-rack ];
        };
        ups-office = mkHost {
          hostName = "ups-office";
          modules = [ ./hosts/ups-office ];
        };
        adsb-office = mkHost {
          hostName = "adsb-office";
          modules = [ ./hosts/adsb-office ];
        };
      };

      checks.aarch64-linux.hackberry-cm5 = import ./.github/ci/hackberry-cm5.nix { host = hackberry; };
      checks.aarch64-linux.uconsole-cm5 =
        import ./.github/ci/uconsole-cm5.nix { host = uconsole; };
      checks.aarch64-linux.uconsole-aio-v2 = import ./.github/ci/uconsole-aio-v2.nix {
        base = uconsole;
        host = uconsoleAio;
      };
      checks.aarch64-linux.wireless-firmware =
        import ./.github/ci/wireless-firmware.nix {
          host = self.nixosConfigurations.streamer-basement-workbench;
        };
      checks.aarch64-linux.local-ntp =
        import ./.github/ci/local-ntp.nix {
          hosts = with self.nixosConfigurations; [ ups-compute-rack ups-office ];
        };
      checks.aarch64-linux.ultrafeeder-firewall =
        import ./.github/ci/ultrafeeder-firewall.nix {
          host = self.nixosConfigurations.ups-office;
        };
    };
}
