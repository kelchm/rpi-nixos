{
  description = "Hackberry Pi CM5 Q20 carrier support for nvmd/nixos-raspberrypi";
  outputs = { self }: {
    nixosModules.hackberry-cm5 = import ./default.nix;
  };
}
