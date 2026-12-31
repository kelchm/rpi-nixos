# The path:.. input points to the current source tree, but Nix resolves its
# dependencies from desktop/flake.lock. A comparison with base.packages alone
# would compare the desktop lock with itself.
{ base, pkgs }:
let
  lock = builtins.fromJSON (builtins.readFile (base.outPath + "/flake.lock"));
  input = node: name: lock.nodes.${node.inputs.${name}};
  root = lock.nodes.${lock.root};
  pi = input root "nixos-raspberrypi";
  matches = node: source:
    node.locked.rev == source.rev && node.locked.narHash == source.narHash;
  inherit (base.inputs) nixpkgs nixos-raspberrypi;
in
assert pkgs.lib.assertMsg
  (matches (input root "nixpkgs") nixpkgs
    && matches pi nixos-raspberrypi
    && matches (input pi "nixpkgs") nixos-raspberrypi.inputs.nixpkgs)
  "The desktop and root disagree on nixpkgs or the Pi platform. Run 'nix flake update --flake ./desktop base' at the repository root.";
pkgs.runCommand "check-handheld-platform" { } "touch $out"
