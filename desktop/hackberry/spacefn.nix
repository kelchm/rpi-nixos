{ pkgs, ... }:
let
  stock = pkgs.callPackage ./stock.nix { };
in {
  programs.handheldKeys = {
    layout = pkgs.runCommand "q20-spacefn.json" { } ''
      ${pkgs.jq}/bin/jq -f ${./spacefn.jq} ${stock} > "$out"
    '';
    bindings = builtins.readFile ./spacefn.lua;
  };
}
