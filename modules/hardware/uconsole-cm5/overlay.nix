{ fetchurl, runCommand, stdenv, dtc, kernel }:
let
  # The CM5 PMIC is on RP1 I2C0 (GPIO 0/1). GPIO 2 is its interrupt,
  # so the older overlay that also enables I2C1 on 2/3 is unsuitable.
  rev = "160c4d1026fac287035b065ecd897b5feedeaa1a";
  src = fetchurl {
    url = "https://raw.githubusercontent.com/ClusterM/ClockworkPi-linux/${rev}/arch/arm/boot/dts/overlays/clockworkpi-uconsole-cm5-overlay.dts";
    hash = "sha256-VG1JpyhbjyQF2A14p2L9VBMYywkNhFhMiqt6oT+wVGA=";
  };
in
runCommand "clockworkpi-uconsole-cm5-overlay" {
  nativeBuildInputs = [ stdenv.cc dtc ];
} ''
  # The stock AXP driver programs charge current and cutoff voltage on
  # probe if given a battery profile. Keep the board's existing settings.
  substitute ${src} panel.dts --replace-fail 'monitored-battery = <&battery>;' ""
  $CC -E -P -nostdinc -I${kernel.src}/include -undef -D__DTS__ \
    -x assembler-with-cpp panel.dts -o panel.pp.dts
  mkdir -p "$out/overlays"
  dtc -@ -I dts -O dtb -o "$out/overlays/clockworkpi-uconsole-cm5.dtbo" panel.pp.dts
''
