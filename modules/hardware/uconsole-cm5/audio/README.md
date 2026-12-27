# CM5 analog playback

The reference cards enable `hardware.uconsole.audio.enable`. To add playback to another system that imports the [uConsole carrier](../), set the same option and reboot the device to load the Pi overlay. This works independently of the AIO V2 and the desktop.

The Pi kernel's [audremap-pi5](https://github.com/raspberrypi/linux/blob/5eafcb4f0fe5b158f2c91895d337cbe93bc55cdb/arch/arm/boot/dts/overlays/audremap-pi5-overlay.dts) creates the `RP1AudioOut` ALSA card on GPIO 12 and 13. The [RP1 driver](https://github.com/raspberrypi/linux/blob/5eafcb4f0fe5b158f2c91895d337cbe93bc55cdb/sound/soc/raspberrypi/rp1_aout.c) accepts stereo, 48 kHz, signed 16-bit playback. The HDMI outputs remain available. This path has no capture device.

The [mainboard](https://github.com/clockworkpi/uConsole/blob/master/clockwork_Mainboard_V3.14_V5_Schematic.pdf) and [adapter](https://github.com/clockworkpi/uConsole/blob/master/clockwork_Adapter_CM4_Schematic.pdf) route the same signal to the jack and speaker amplifiers. Keep SPI0 disabled. GPIO 10 is the headphone detector and GPIO 11 enables the speakers. The [CM5 jack implementation](https://github.com/yota9/uconsole-cm5/blob/master/overlay/uconsole-audio-cm5-overlay.dts) documents the pull-up and active-high detect signal.

The controller watches ALSA open and close events and jack edges. It finds the RP1 controller by label and the playback card by ALSA ID. It keeps the amplifier off when the PCM is closed or a plug is detected. PipeWire normally holds the PCM open for a few seconds after playback. The service does not poll while idle or give the desktop account GPIO permissions.

**Turn down the output before inserting headphones.** The jack and speakers share one volume, and there is no separate jack volume memory.

## Hardware checks

1. Verify `RP1AudioOut` in `/proc/asound/cards`. Inspect `systemctl status uconsole-audio` and `journalctl -b -u uconsole-audio`.
2. Play a quiet stereo test at low volume. Check `pinctrl get 11` during playback, then after the RP1 PCM closes. Expect high, then low.
3. With volume low, insert headphones during playback. Check that GPIO 10 goes high, GPIO 11 goes low, the speakers mute and both channels play through the jack. Unplug and confirm the speakers return. Repeat on battery and listen for clicks at shutdown.
4. With playback stopped, restart WirePlumber. Confirm the **uConsole** output returns.
