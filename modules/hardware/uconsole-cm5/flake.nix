{
  description = "ClockworkPi uConsole CM5 carrier support for nvmd/nixos-raspberrypi";

  outputs = { self }: {
    nixosModules.uconsole-cm5 = import ./default.nix;
  };
}
