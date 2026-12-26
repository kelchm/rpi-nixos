# Vendored from nixpkgs (2aabd8a46fd9261d3cbbc5f95a53a33220aa56f2). The source
# and version come from the flake's nqptp input, paired with pkgs/shairport-sync.nix.
# Originally vendored for nixos-26.05 (which shipped 1.2.8 / smi10); nixos-26.11
# now ships 1.2.9 (smi11). The streamer role checks that the two sources agree.
{
  lib,
  stdenv,
  src,
  version,
  autoreconfHook,
  pkg-config,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "nqptp";
  inherit src version;

  nativeBuildInputs = [
    autoreconfHook
    pkg-config
  ];

  postInstall = ''
    mkdir -p $out/lib/systemd/system
    cp nqptp.service $out/lib/systemd/system
  '';

  meta = {
    homepage = "https://github.com/mikebrady/nqptp";
    description = "Daemon and companion application to Shairport Sync that monitors timing data from any PTP clocks";
    license = lib.licenses.gpl2Only;
    mainProgram = "nqptp";
    maintainers = with lib.maintainers; [
      jordanisaacs
      adamcstephens
    ];
    platforms = lib.platforms.linux ++ lib.platforms.freebsd;
  };
})
