{ raspberrypiWirelessFirmware, fetchFromGitHub }:
# Raspberry Pi reverted the November BCM43455 update in rpt4. Drop the
# override when the platform moves off this pin. Retain nvmd's Bluetooth
# source, packaging and brcmfmac options.
if raspberrypiWirelessFirmware.version != "2026-11-23" then
  raspberrypiWirelessFirmware
else
  raspberrypiWirelessFirmware.overrideAttrs (old: {
    version = "2026-12-09";
    srcs = map (src:
      if src.name == "firmware-nonfree" then fetchFromGitHub {
        name = "firmware-nonfree";
        owner = "RPi-Distro";
        repo = "firmware-nonfree";
        rev = "323b1ec66b69c7b8f0f5cfa47e282d085b2e129e";
        hash = "sha256-szbtV7L2CeH1+AaHlup5HUqWb0laK6Q0NzQ/1UYRK0c=";
      } else src
    ) old.srcs;
  })
