{ config, lib, pkgs, handheldUser, nixarchy, ... }:
{
  imports = [ nixarchy.nixosModules.nixarchy ./encrypted-login.nix ];

  programs.nixarchy = {
    enable = true;
    user = handheldUser;
    displayManagerBackend = lib.mkDefault "greetd";
    greeterThemeUser = handheldUser;
    preinstalls = false;
    apps.omacalc.enable = true;
    apps.omawrite.enable = true;
    menu.default = "omarchy";
    # The SD images have no encrypted disk to unlock.
    bootSplash = lib.mkDefault "off";
    binaryCaches = false;
    mcp = false;
    nixSkills = false;
    owe.enable = false;
    languageServer = false;
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    users.${handheldUser} = {
      imports = [ nixarchy.homeManagerModules.nixarchy ];
      home.stateVersion = "26.11";
      programs.nixarchy = {
        enable = true;
        defaultTheme = "tokyo-night";
        defaultPluginSet.rebuild.src = lib.mkForce (pkgs.callPackage ./rebuild-panel.nix { inherit nixarchy; });
        defaultPlugins = {
          pkg = false;
          flatsnap = false;
          gitlab = false;
          github = false;
          herdr = false;
          podman = false;
          gliff-manager = false;
          distrobox = false;
          microvm = false;
          devenv = false;
          menu = false;
          ai-mirror = false;
        };
      };
      services.nixi.enable = false;
    };
  };

  # The greeter owns VT1. Keep a normal login on VT2, including if the
  # compositor can't start, and wait for the card's local password setup.
  systemd.targets.getty.wants = [ "getty@tty2.service" ];
  systemd.services.greetd = lib.mkIf config.services.greetd.enable {
    after = [ "home-manager-${handheldUser}.service" ];
  };
  services.displayManager.autoLogin.enable = lib.mkDefault false;
  services.upower.enable = true;
  services.avahi.enable = false;
  services.printing.enable = false;
  services.locate.enable = false;
  virtualisation.docker.rootless = { enable = false; setSocketVariable = false; };
  programs.gpu-screen-recorder.enable = false;
  hardware.i2c.enable = false;

  # Desktop integrations must not expose extra inbound services.
  networking.firewall.allowedTCPPorts = lib.mkForce config.services.openssh.ports;
  networking.firewall.allowedUDPPorts = lib.mkForce [ ];
  networking.networkmanager.wifi.powersave = null;
  networking.networkmanager.settings = lib.mkForce { };
  # Nixarchy supplies the Omarchy tools, including its Chromium launcher
  # that reads chromium-flags.conf. A second Chromium would shadow it.
  environment.systemPackages = [ pkgs.mise ];
}
