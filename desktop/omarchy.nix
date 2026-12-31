nixarchy:
{ config, lib, pkgs, ... }:
let
  user = config.programs.nixarchy.user;
  # Prefer handheld settings over Nixarchy's mkDefault values and let the host override them.
  handheldDefault = lib.mkOverride 900;
in
{
  imports = [ nixarchy.nixosModules.nixarchy ./encrypted-login.nix ];

  assertions = [{
    assertion = user != null && (config.users.users.${user}.isNormalUser or false);
    message = "Set programs.nixarchy.user to an existing normal account for the handheld desktop.";
  }];

  programs.nixarchy = {
    enable = true;
    displayManagerBackend = lib.mkDefault "greetd";
    greeterThemeUser = lib.mkDefault user;
    preinstalls = lib.mkDefault false;
    apps.omacalc.enable = lib.mkDefault true;
    apps.omawrite.enable = lib.mkDefault true;
    menu.default = lib.mkDefault "omarchy";
    bootSplash = lib.mkDefault "off";
    binaryCaches = lib.mkDefault false;
    mcp = lib.mkDefault false;
    nixSkills = lib.mkDefault false;
    owe.enable = lib.mkDefault false;
    languageServer = lib.mkDefault false;
  };

  home-manager = {
    useGlobalPkgs = lib.mkDefault true;
    useUserPackages = lib.mkDefault true;
    users.${user} = {
      imports = [ nixarchy.homeManagerModules.nixarchy ];
      home.stateVersion = lib.mkDefault config.system.stateVersion;
      programs.nixarchy = {
        enable = true;
        defaultTheme = lib.mkDefault "tokyo-night";
        defaultPluginSet.rebuild.src = lib.mkForce (pkgs.callPackage ./rebuild-panel.nix { inherit nixarchy; });
        defaultPlugins = lib.genAttrs [
          "pkg" "flatsnap" "gitlab" "github" "herdr" "podman" "gliff-manager"
          "distrobox" "microvm" "devenv" "menu" "ai-mirror"
        ] (_: handheldDefault false);
      };
      services.nixi.enable = handheldDefault false;
    };
  };

  systemd.services.greetd = lib.mkIf (config.services.greetd.enable && user != null) {
    after = [ "home-manager-${user}.service" ];
  };
  services.upower.enable = lib.mkDefault true;
  services.avahi.enable = handheldDefault false;
  services.printing.enable = handheldDefault false;
  services.locate.enable = handheldDefault false;
  virtualisation.docker.rootless = {
    enable = handheldDefault false;
    setSocketVariable = handheldDefault false;
  };
  programs.gpu-screen-recorder.enable = handheldDefault false;
  hardware.i2c.enable = handheldDefault false;

  # Use Nixarchy's Chromium launcher, which reads chromium-flags.conf.
  environment.systemPackages = [ pkgs.mise ];
}
