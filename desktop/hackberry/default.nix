{ ... }:
{
  imports = [
    ./guide.nix
    (import ../handheld.nix {
      name = "hackberry";
      panel = ./panel.lua;
      keyboard = ./keyboard.lua;
      shell = ./shell.jq;
      window = "660, 580";
      wideWindow = "660, 580";
      extraSetup = ''
        substituteInPlace "$apps/system.lua" \
          --replace-fail 'size = { 920, 480 }' 'size = { 660, 480 }'
        substituteInPlace "$root/config/foot/foot.ini" --replace-fail 'pad=14x14' 'pad=5x5'
      '';
    })
  ];
}
