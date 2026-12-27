"""Manage the CM5 uConsole speaker amplifier while the RP1 PCM is open."""

import select
import signal
import sys
from datetime import timedelta
from pathlib import Path

import gpiod
from gpiod.line import Bias, Direction, Edge, Value
from inotify_simple import INotify, flags


HEADPHONES = 10  # Pulled low by the empty jack. An open contact mutes.
AMPLIFIER = 11
CARD = Path("/proc/asound/RP1AudioOut")
SETTLE = timedelta(milliseconds=50)


def rp1():
    for path in Path("/dev").glob("gpiochip*"):
        with gpiod.Chip(str(path)) as chip:
            if chip.get_info().label == "pinctrl-rp1":
                return str(path)
    raise RuntimeError("RP1 GPIO controller unavailable")


def playback_paths(alias=CARD):
    card = alias.resolve(strict=True)
    if (card / "id").read_text().strip() != "RP1AudioOut":
        raise RuntimeError("Unexpected sound card")
    number = int(card.name.removeprefix("card"))
    return Path(f"/dev/snd/pcmC{number}D0p"), card / "pcm0p/sub0/status"


def speaker_needed(status, jack):
    # OPEN and SETUP precede RUNNING. Waiting for RUNNING would miss the
    # first sound because inotify wakes on PCM open and close, not trigger.
    return (jack == Value.INACTIVE and status.startswith("state: ")
            and not status.startswith(("state: DISCONNECTED", "state: SUSPENDED")))


def watch_pcm(events, pcm):
    # DELETE_SELF on the PCM can be delayed until the last open handle
    # closes. Its directory reports the unlink even with a player attached.
    events.add_watch(pcm.parent, flags.DELETE | flags.MOVED_FROM)
    events.add_watch(pcm, flags.OPEN | flags.CLOSE_WRITE | flags.CLOSE_NOWRITE
                    | flags.MOVE_SELF | flags.DELETE_SELF)


def monitor(lines, events, pcm, status):
    while True:
        try:
            current = status.read_text()
        except FileNotFoundError:
            return  # ALSA disconnected before we processed the directory event.
        enabled = speaker_needed(current, lines.get_value(HEADPHONES))
        lines.set_value(AMPLIFIER, Value.ACTIVE if enabled else Value.INACTIVE)
        ready, _, _ = select.select([lines.fd, events.fd], [], [])
        if lines.fd in ready:
            # Mute at the first edge. Wait out contact bounce before enabling.
            lines.set_value(AMPLIFIER, Value.INACTIVE)
            lines.read_edge_events()
            while lines.wait_edge_events(SETTLE):
                lines.read_edge_events()
        if events.fd in ready:
            for event in events.read():
                if event.mask & flags.Q_OVERFLOW:
                    raise RuntimeError("Lost PCM events, restarting the watch")
                if (event.mask & (flags.IGNORED | flags.DELETE_SELF | flags.MOVE_SELF)
                        or event.name == pcm.name and event.mask & (flags.DELETE | flags.MOVED_FROM)):
                    return  # udev starts us again when the device returns.


def terminate(signum, frame):
    sys.exit(0)


def main():
    signal.signal(signal.SIGTERM, terminate)
    output = gpiod.LineSettings(direction=Direction.OUTPUT, output_value=Value.INACTIVE)
    if sys.argv[1:] == ["--off"]:
        with gpiod.request_lines(rp1(), consumer="uconsole-mute", config={AMPLIFIER: output}):
            return

    detect = gpiod.LineSettings(direction=Direction.INPUT, bias=Bias.PULL_UP,
                                edge_detection=Edge.BOTH)
    pcm, status = playback_paths()
    with gpiod.request_lines(rp1(), consumer="uconsole-audio",
                             config={HEADPHONES: detect, AMPLIFIER: output}) as lines:
        try:
            with INotify() as events:
                # Watch first and read the actual status after every wakeup.
                # A process can open and close ALSA before we read either event.
                watch_pcm(events, pcm)
                monitor(lines, events, pcm, status)
        finally:
            lines.set_value(AMPLIFIER, Value.INACTIVE)


if __name__ == "__main__":
    main()
