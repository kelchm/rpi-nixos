{ lib, pkgs, ... }:
{
  programs.handheldKeys = {
    enable = lib.mkDefault true;
    board = lib.mkDefault ./q20.json;
    layout = lib.mkDefault (pkgs.callPackage ./stock.nix { });
  };
}
