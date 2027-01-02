{ config, lib, pkgs, ... }:
let
  cfg = config.programs.handheldLogin;
  user = config.programs.nixarchy.user;
  pam = config.security.pam;
  auth = pam.services.sddm-autologin.rules.auth;
  # Keep SDDM's nologin, minimum UID and account/session policies.
  afterPermit = auth.permit.order;
  check = offset: modulePath: args: {
    order = afterPermit + offset;
    control = "requisite";
    inherit modulePath args;
  };
in
{
  options.programs.handheldLogin.enable = lib.mkEnableOption
    "one verified Omarchy login per boot from an interactive LUKS root unlock";

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.any (name: config.fileSystems."/".device == "/dev/mapper/${name}")
          (builtins.attrNames config.boot.initrd.luks.devices);
        message = "Handheld login requires a directly mapped LUKS root in the initrd.";
      }
      {
        assertion = config.users.mutableUsers && config.users.users.${user}.isNormalUser
          && config.services.gnome.gnome-keyring.enable && pam.services.login.enableGnomeKeyring;
        message = "Handheld login requires a mutable local account and GNOME login keyring.";
      }
    ];

    programs.nixarchy.displayManagerBackend = "sddm";
    services.displayManager = {
      defaultSession = "omarchy";
      autoLogin = { enable = true; inherit user; };
      sddm.autoLogin.relogin = false;
    };
    systemd.services.display-manager = {
      after = [ "home-manager-${user}.service" ];
      serviceConfig.KeyringMode = "inherit";
    };

    # Only the initial SDDM attempt can consume the cached boot password.
    # Claim it before loadkey, even on failure. /run survives service restarts.
    security.pam.services.sddm-autologin.rules.auth = {
      owner = check 1 "${pam.package}/lib/security/pam_succeed_if.so" [ "user" "=" user ];
      once = check 2 "${pam.package}/lib/security/pam_exec.so" [
        "quiet" "type=auth" "${pkgs.coreutils}/bin/mkdir" "-m" "0700" "/run/handheld-login-attempted"
      ];
      boot-key = check 3 "${config.systemd.package}/lib/security/pam_systemd_loadkey.so" [ ];
      local-password = check 4 pam.pam_unixModulePath [ "use_first_pass" ];
      gnome_keyring = {
        order = afterPermit + 5;
        control = "optional";
        modulePath = "${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so";
      };
    };

    # Drop the inherited kernel session keyring before the desktop starts.
    # GNOME Keyring already has its own PAM session data at this point.
    security.pam.services.sddm-autologin.rules.session.keyinit = {
      order = pam.services.sddm-autologin.rules.session.sddm.order - 1;
      control = "required";
      modulePath = "${pam.package}/lib/security/pam_keyinit.so";
      args = [ "force" "revoke" ];
    };

    # Enable only the password rule. A regular passwd authentication check
    # must never try to open or create a collection with a recovery key.
    security.pam.services.passwd.rules.password = {
      unix.control = lib.mkForce "requisite";
      gnome_keyring = {
        enable = lib.mkForce true;
        control = lib.mkForce "required";
      };
    };

    # passwd can commit the account while a keyring update fails. Check the
    # running daemon independently before marking the transaction complete.
    security.pam.services.handheld-keyring = {
      useDefaultRules = false;
      rules.auth = {
        local-password = {
          order = 100;
          control = "requisite";
          modulePath = pam.pam_unixModulePath;
        };
        gnome_keyring = {
          order = 200;
          control = "required";
          modulePath = "${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so";
        };
      };
    };
    environment.systemPackages = [ pkgs.cryptsetup pkgs.seahorse ];
  };
}
