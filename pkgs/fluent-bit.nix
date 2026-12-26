# Host nixpkgs' fluent-bit, built from the flake's fluent-bit input so the Pis
# stay on the release home-lab's host collectors pin (nixos-26.11 ships 5.1.5;
# home-lab tracks 5.2.x). Drop once host nixpkgs matches home-lab's pin.
{ fluent-bit, src, version }:

fluent-bit.overrideAttrs { inherit src version; }
