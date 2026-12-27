import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, call, patch

from gpiod.line import Value
from inotify_simple import INotify, flags

import amp


class AmplifierTests(unittest.TestCase):
    def test_card_number_comes_from_alsa(self):
        with tempfile.TemporaryDirectory() as tmp:
            card = Path(tmp) / "card7"
            card.mkdir()
            alias = card.parent / "RP1AudioOut"
            alias.symlink_to(card)
            (card / "id").write_text("RP1AudioOut\n")
            self.assertEqual(amp.playback_paths(alias),
                             (Path("/dev/snd/pcmC7D0p"), card / "pcm0p/sub0/status"))
            (card / "id").write_text("vc4hdmi0\n")
            with self.assertRaises(RuntimeError):
                amp.playback_paths(alias)

    def test_speaker_requires_playback_and_an_empty_jack(self):
        for status in ("closed\n", "", "unknown", "state: DISCONNECTED\n", "state: SUSPENDED\n",
                       "state: SETUP\n", "state: RUNNING\n"):
            self.assertFalse(amp.speaker_needed(status, Value.ACTIVE))
            self.assertFalse(amp.speaker_needed(status, None))
            self.assertEqual(amp.speaker_needed(status, Value.INACTIVE),
                             status in ("state: SETUP\n", "state: RUNNING\n"))

    @patch("amp.select.select")
    def test_insert_unplug_and_close(self, wait):
        lines = Mock(fd=11)
        events = Mock(fd=12)
        status = Mock()
        off = call(amp.AMPLIFIER, Value.INACTIVE)
        on = call(amp.AMPLIFIER, Value.ACTIVE)
        status.read_text.side_effect = ["state: SETUP", "state: RUNNING", "state: RUNNING", "closed"]
        lines.get_value.side_effect = [Value.INACTIVE, Value.ACTIVE, Value.INACTIVE, Value.INACTIVE]
        lines.wait_edge_events.side_effect = [True, False, False]
        wait.side_effect = [([fd], [], []) for fd in (11, 11, 12, 12)]
        events.read.side_effect = [[Mock(mask=flags.CLOSE_WRITE)], [Mock(mask=flags.DELETE_SELF)]]
        amp.monitor(lines, events, Path("pcmC7D0p"), status)
        self.assertEqual(lines.set_value.call_args_list, [on, off, off, off, on, off])
        self.assertEqual(lines.read_edge_events.call_count, 3)

    def test_status_disappears_before_removal_event(self):
        status = Mock()
        status.read_text.side_effect = FileNotFoundError
        lines = Mock()
        amp.monitor(lines, Mock(), Path("pcmC7D0p"), status)
        lines.set_value.assert_not_called()

    def test_removed_while_held_open(self):
        with tempfile.TemporaryDirectory() as tmp, INotify() as events:
            pcm = Path(tmp) / "pcmC7D0p"
            with pcm.open("wb") as player:
                amp.watch_pcm(events, pcm)
                pcm.unlink()
                changes = events.read(timeout=500)
                self.assertFalse(player.closed)
                self.assertTrue(any(e.mask & flags.DELETE and e.name == pcm.name for e in changes))
