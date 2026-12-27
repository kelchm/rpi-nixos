"""Exercise the real GTK rows with isolated temporary regulator files."""

import tempfile
from pathlib import Path
from unittest.mock import patch

import panel
from panel import Adw, Gdk, Gtk, Panel, aio, palette


def check(directory):
    panel.THEME = directory / "colors.toml"
    aio.DRIVER = directory
    aio.RTC = directory / "rtc"
    for name in ("usb", "gps", "lora"):
        path = aio.state_file(name)
        path.parent.mkdir()
        path.write_text("disabled\n")
    app = Adw.Application(application_id="io.github.kelchm.AioTest")
    app.register()
    window = Panel(app)
    window.present()
    usb = window.rows["usb"][0]
    gps = window.rows["gps"][0]
    missing, label = window.rows["sdr"]
    assert not missing.get_sensitive() and label.get_label() == "Unavailable"
    assert not usb.get_active()
    usb.set_active(True)
    assert aio.power("usb")
    # The CLI can turn USB off between two refreshes.
    aio.set_power("usb", False)
    with patch.object(aio, "set_power") as write:
        usb.set_active(False)
        assert window.get_visible_dialog() is None
        write.assert_not_called()
    usb.set_active(True)
    with patch.object(aio, "set_power") as write:
        usb.set_active(False)
        dialog = window.get_visible_dialog()
        assert isinstance(dialog, Adw.AlertDialog)
        assert dialog.get_default_response() == "cancel"
        assert usb.get_active()
        dialog.close()
        write.assert_not_called()
    assert aio.power("usb")
    window.confirm_usb(None, "off")
    assert not aio.power("usb")

    with patch.object(aio, "set_power", side_effect=PermissionError) as write:
        gps.set_active(True)
        assert not gps.get_active()
        write.assert_called_once_with("gps", True)
    aio.set_power("gps", True)
    with patch.object(aio, "set_power") as write:
        window.refresh()
        write.assert_not_called()
        assert gps.get_active()
    assert window.rtc_status.get_label() == "Not detected"

    initial = palette()
    panel.THEME.write_text('background="#fafafa"\nforeground="#222222"\naccent="#445588"')
    window.refresh()
    assert window.colors == ["#fafafa", "#222222", "#445588"]
    panel.THEME.write_text('background="invalid";')
    assert palette() == initial
    icons = Gtk.IconTheme.get_for_display(Gdk.Display.get_default())
    assert icons.has_icon("uconsole-radio-symbolic")
    assert icons.has_icon("uconsole-spectrum-symbolic")
    window.close()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        check(Path(tmp))
