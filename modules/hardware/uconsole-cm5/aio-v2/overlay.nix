{ lib, runCommand, writeText, dtc }:
let
  # GPIOs enable the power switches. No boot-on or always-on constraints.
  switches = { usb = 23; gps = 27; lora = 16; sdr = 7; };
  output = name: pin: ''
    aio_${name}: regulator-aio-${name} {
      compatible = "regulator-fixed";
      regulator-name = "uconsole-aio-${name}";
      gpio = <&rp1_gpio ${toString pin} 0>;
      enable-active-high;
    };
    uconsole-aio-${name} {
      compatible = "regulator-output";
      vout-supply = <&aio_${name}>;
    };
  '';
  source = writeText "hackergadgets-aio-v2.dts" ''
    /dts-v1/;
    /plugin/;
    / {
      compatible = "brcm,bcm2712";
      fragment@0 {
        target-path = "/";
        __overlay__ {
          ${lib.concatStringsSep "\n" (lib.mapAttrsToList output switches)}
        };
      };
      // i2c_csi_dsi0 resolves to the PMIC bus on CM4IO base trees.
      // Use the physical CM5 bus on GPIO38/39 on both variants.
      fragment@1 {
        target = <&rp1_i2c6>;
        __overlay__ {
          #address-cells = <1>;
          #size-cells = <0>;
          pinctrl-names = "default";
          pinctrl-0 = <&rp1_i2c6_38_39>;
          status = "okay";
          rtc@51 {
            compatible = "nxp,pcf85063a";
            reg = <0x51>;
          };
        };
      };
    };
  '';
in
runCommand "hackergadgets-aio-v2-overlay" {
  nativeBuildInputs = [ dtc ];
} ''
  mkdir -p "$out/overlays"
  dtc -@ -I dts -O dtb -o "$out/overlays/hackergadgets-aio-v2.dtbo" ${source}
''
