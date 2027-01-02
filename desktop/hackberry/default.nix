{ pkgs, ... }:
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
        # The boot wordmark is 800 pixels wide and this panel is 720. Its
        # frames and final image must shrink together to stay aligned.
        theme="$out/share/plymouth/themes/omarchy"
        ${pkgs.imagemagick}/bin/mogrify -define png:format=png32 -resize 80% \
          "$theme/logo.png" "$theme"/frame-*.png
      '';
    })
  ];

  # The 72 mm panel reports about 254 DPI. Plymouth would double its artwork
  # and push most of it off the 720 pixel screen.
  boot.plymouth.extraConfig = "DeviceScale=1";
}
