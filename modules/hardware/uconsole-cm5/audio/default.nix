{ config, lib, pkgs, ... }:
let
  python = pkgs.python3.withPackages (ps: [ ps.gpiod ps.inotify-simple ]);
  amp = "${python}/bin/python3 -I ${./amp.py}";
in
{
  options.hardware.uconsole.audio.enable = lib.mkEnableOption
    "uConsole CM5 analog playback with automatic speaker muting";

  config = lib.mkIf config.hardware.uconsole.audio.enable {
    # The Pi 5 overlay already supplies the ASoC card, codec and pins 12/13.
    hardware.raspberry-pi.config.cm5.dt-overlays.audremap-pi5.enable = true;

    # Omarchy displays node.nick ahead of node.description. Keep the
    # stable ALSA node name intact for routing and saved preferences.
    services.pipewire.wireplumber.extraConfig."56-uconsole-output" = {
      "monitor.alsa.rules" = [{
        matches = [{ "node.name" = "alsa_output.platform-rp1_audio_out_simple_card_0.stereo-fallback"; }];
        actions."update-props" = {
          "node.nick" = "uConsole";
          "node.description" = "uConsole";
        };
      }];
    };

    # Match the card identity, never an ALSA index. Start once the PCM exists,
    # including when its driver loads after the rest of the sound subsystem.
    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="sound", KERNEL=="pcmC*D0p", ATTRS{id}=="RP1AudioOut", \
        TAG+="systemd", ENV{SYSTEMD_WANTS}+="uconsole-audio.service"
    '';

    systemd.services.uconsole-audio = {
      description = "uConsole speaker amplifier and headphone detection";
      startLimitIntervalSec = 60;
      startLimitBurst = 5;
      serviceConfig = {
        Type = "exec";
        ExecStart = amp;
        # The GPIO controller can hold the last value across a process crash.
        ExecStopPost = "${amp} --off";
        Restart = "on-failure";
        RestartSec = 3;
        DynamicUser = true;
        SupplementaryGroups = [ "gpio" "audio" ];
        DevicePolicy = "closed";
        DeviceAllow = [ "char-gpiochip rw" "char-alsa r" ];
        NoNewPrivileges = true;
        ProtectHome = true;
        ProtectSystem = "strict";
      };
    };
  };
}
