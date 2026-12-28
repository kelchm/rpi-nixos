name:
{ config, lib, pkgs, specialArgs, ... }:
let user = specialArgs.handheldUser or "nixos"; in
{
  # These locked initial values are used only when creating the accounts.
  # Mutable users let the locally chosen password survive the next boot.
  users.users.root.initialHashedPassword = "!";
  users.users.${user} = {
    isNormalUser = true;
    initialHashedPassword = "!";
    extraGroups = [ "wheel" "networkmanager" "video" ];
  };

  systemd.services."${name}-password" = {
    description = "Set the local ${name} password";
    wantedBy = [ "getty.target" ];
    before = [ "getty@tty1.service" ];
    # Wait for host key generation so its status line cannot interrupt passwd.
    after = [
      "systemd-vconsole-setup.service"
      "systemd-user-sessions.service"
      "sshd-keygen.service"
    ];
    unitConfig.ConditionPathExists = "!/var/lib/${name}/password-set";
    serviceConfig = {
      Type = "oneshot";
      StateDirectory = name;
      StandardInput = "tty";
      StandardOutput = "tty";
      StandardError = "tty";
      TTYPath = "/dev/tty1";
      TTYReset = true;
      TTYVHangup = true;
      TTYVTDisallocate = true;
      TimeoutStartSec = "infinity";
    };
    script = ''
      # Keep tty1 in setup if the password prompt is interrupted.
      trap "" INT QUIT TSTP
      echo "Set a password for the local user ${user}."
      until ${pkgs.shadow}/bin/passwd ${user}; do
        sleep 1
      done
      touch /var/lib/${name}/password-set
    '';
  };
  # Preserve the original per-device marker across image upgrades.
  systemd.services.greetd = lib.mkIf config.services.greetd.enable {
    after = [ "${name}-password.service" ];
    unitConfig.ConditionPathExists = "/var/lib/${name}/password-set";
  };

  services.getty.helpLine = "Log in as ${user}. Use nmtui to join a wireless network.";

  # No listener until the operator has provisioned a public key locally.
  services.openssh = {
    enable = true;
    settings = {
      AllowUsers = [ user ];
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };
  systemd.services.sshd.unitConfig.ConditionFileNotEmpty = [
    "|/home/${user}/.ssh/authorized_keys"
    "|/etc/ssh/authorized_keys.d/${user}"
  ];
}
