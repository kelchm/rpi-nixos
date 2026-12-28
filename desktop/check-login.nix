{ host, source }:
let
  inherit (host) pkgs;
  inherit (pkgs) lib;
  # Evaluate a directly mapped root without building an install image.
  test = host.extendModules {
    modules = [{
      programs.handheldLogin.enable = true;
      boot.initrd.luks.devices.test-root.device = "/dev/disk/by-label/test-root";
      fileSystems."/".device = lib.mkForce "/dev/mapper/test-root";
    }];
  };
  inherit (test) config;
  services = config.security.pam.services;
  rules = services.sddm-autologin.rules.auth;
  password = services.passwd.rules.password;
in
assert !host.config.programs.handheldLogin.enable;
assert host.config.systemd.services.hackberry-password.enable && host.config.sdImage.expandOnBoot;
assert !config.systemd.services.hackberry-password.enable && !config.sdImage.expandOnBoot;
assert config.services.displayManager.sddm.enable && !config.services.greetd.enable;
assert config.services.displayManager.sessionData.autologinSession == "omarchy";
assert !config.services.displayManager.sddm.autoLogin.relogin;
assert config.systemd.services.display-manager.serviceConfig.KeyringMode == "inherit";
assert builtins.all (rule: rule.enable && rule.control == "requisite")
  [ rules.owner rules.once rules.boot-key rules.local-password ];
assert rules.owner.order < rules.once.order && rules.once.order < rules.boot-key.order
  && rules.boot-key.order < rules.local-password.order
  && rules.local-password.order < rules.gnome_keyring.order;
assert lib.elem "use_first_pass" rules.local-password.args;
assert services.sddm-autologin.rules.session.keyinit.order
  < services.sddm-autologin.rules.session.sddm.order;
assert !lib.hasInfix "pam_systemd_loadkey" services.login.text;
assert !(services.passwd.rules.auth.gnome_keyring.enable or false);
assert services.handheld-keyring.rules.auth.local-password.control == "requisite";
assert services.handheld-keyring.rules.auth.gnome_keyring.control == "required";
assert password.unix.control == "requisite" && password.gnome_keyring.enable
  && password.gnome_keyring.control == "required" && password.gnome_keyring.settings.use_authtok;
pkgs.runCommand "check-handheld-login" { nativeBuildInputs = [ pkgs.patch ]; } ''
  cp ${source}/bin/omarchy-drive-password .
  chmod +w omarchy-drive-password
  patch --fuzz=0 -p1 < ${./drive-password.patch}
  bash -n omarchy-drive-password
  bash ${./test-password.sh}
  touch "$out"
''
