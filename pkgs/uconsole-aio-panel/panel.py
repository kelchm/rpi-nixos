"""Local and desktop power controls for the HackerGadgets AIO V2."""

import os
import re
import sys
import tomllib
from pathlib import Path

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Adw, Gdk, GLib, Gtk

import aio

ROWS = {
    "usb": ("Internal USB", "Internal port and Wi-Fi adapter", "drive-harddisk-usb-symbolic"),
    "gps": ("GPS", "Satellite receiver", "find-location-symbolic"),
    "lora": ("LoRa", "Long-range radio", "network-cellular-symbolic"),
    "sdr": ("RTL-SDR", "Software-defined radio", "uconsole-spectrum-symbolic"),
}
THEME = Path.home() / ".local/state/omarchy/current/theme/colors.toml"


def palette():
    """Read only colors from Omarchy's active theme. Fall back to Tokyo Night."""
    try:
        with THEME.open("rb") as file:
            values = tomllib.load(file)
        colors = [values[k] for k in ("background", "foreground", "accent")]
        if all(isinstance(v, str) and re.fullmatch("#[0-9a-fA-F]{6}", v) for v in colors):
            return colors
    except (OSError, ValueError, KeyError):
        pass
    return ["#1a1b26", "#c0caf5", "#7aa2f7"]


class Panel(Adw.ApplicationWindow):
    def __init__(self, application):
        super().__init__(application=application, title="uConsole Accessories",
                         default_width=474, default_height=480)
        self.rows = {}
        self.states = {}
        self.usb_dialog = None
        self.css = Gtk.CssProvider()
        self.colors = None
        Gtk.StyleContext.add_provider_for_display(
            self.get_display(), self.css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        toolbar = Adw.ToolbarView()
        self.toasts = Adw.ToastOverlay()
        self.set_content(self.toasts)
        self.toasts.set_child(toolbar)

        content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18,
                          margin_top=12, margin_bottom=20, margin_start=20, margin_end=20)
        kiosk = bool(os.getenv("UCONSOLE_AIO_KIOSK"))
        if kiosk:
            heading = Gtk.Box(spacing=12)
            title = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, hexpand=True, spacing=3)
            title.append(Gtk.Label(label="uConsole  /  AIO V2", xalign=0, css_classes=["accent", "heading"]))
            title.append(Gtk.Label(label="Accessory power", xalign=0, css_classes=["title-1"]))
            heading.append(title)
            close = Gtk.Button(icon_name="window-close-symbolic", tooltip_text="Close (Esc)",
                               css_classes=["circular"], valign=Gtk.Align.CENTER)
            close.connect("clicked", lambda *_: self.close())
            heading.append(close)
            content.append(heading)
        else:
            header = Adw.HeaderBar()
            header.set_title_widget(Adw.WindowTitle(
                title="uConsole Accessories", subtitle="HackerGadgets AIO V2"
            ))
            toolbar.add_top_bar(header)
        group = Adw.PreferencesGroup(title="USB and radios")
        self.summary = Gtk.Label(css_classes=["dim-label"])
        group.set_header_suffix(self.summary)
        content.append(group)

        for name, (title, description, icon) in ROWS.items():
            row = Adw.SwitchRow(title=title, subtitle=description, height_request=64)
            row.add_prefix(Gtk.Image(icon_name=icon, pixel_size=22))
            state = Gtk.Label(css_classes=["dim-label"], width_chars=3, xalign=0)
            row.add_suffix(state)
            row.connect("notify::active", self.changed, name)
            group.add(row)
            self.rows[name] = (row, state)

        clock = Adw.PreferencesGroup()
        self.rtc = Adw.ActionRow(title="Real-time clock")
        self.rtc.add_prefix(Gtk.Image(icon_name="alarm-symbolic", pixel_size=22))
        self.rtc_status = Gtk.Label(css_classes=["dim-label"])
        self.rtc.add_suffix(self.rtc_status)
        clock.add(self.rtc)
        content.append(clock)
        if kiosk:
            content.append(Gtk.Label(label="↑ ↓   Navigate        Space   Switch        Esc   Close",
                                     css_classes=["dim-label"]))
        clamp = Adw.Clamp(maximum_size=552, tightening_threshold=420,
                          valign=Gtk.Align.CENTER, child=content)
        toolbar.set_content(Gtk.ScrolledWindow(child=clamp, hscrollbar_policy=Gtk.PolicyType.NEVER))
        keys = Gtk.EventControllerKey()
        keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        keys.connect("key-pressed", self.key)
        self.add_controller(keys)

        self.refresh()
        for row, _ in self.rows.values():
            if row.get_sensitive():
                self.set_focus(row)
                self.set_focus_visible(kiosk)
                break
        self.timer = GLib.timeout_add_seconds(1, self.refresh)
        self.connect("close-request", self.cleanup)

    def cleanup(self, *_):
        GLib.source_remove(self.timer)
        Gtk.StyleContext.remove_provider_for_display(self.get_display(), self.css)
        return False

    def key(self, controller, keyval, keycode, modifiers):
        if self.get_visible_dialog():
            return False
        if keyval == Gdk.KEY_Escape:
            self.close()
            return True
        return False

    def refresh(self):
        colors = palette()
        if colors != self.colors:
            self.colors = colors
            bg, fg, accent = colors
            color = Gdk.RGBA()
            color.parse(bg)
            brightness = 0.299 * color.red + 0.587 * color.green + 0.114 * color.blue
            scheme = (Adw.ColorScheme.FORCE_DARK if brightness < 0.5
                      else Adw.ColorScheme.FORCE_LIGHT)
            Adw.StyleManager.get_default().set_color_scheme(scheme)
            self.css.load_from_string(f"""
                :root {{
                    --window-bg-color: {bg};
                    --window-fg-color: {fg};
                    --card-bg-color: color-mix(in srgb, {bg} 92%, {fg});
                    --card-fg-color: {fg};
                    --headerbar-bg-color: {bg};
                    --headerbar-fg-color: {fg};
                    --dialog-bg-color: color-mix(in srgb, {bg} 90%, {fg});
                    --dialog-fg-color: {fg};
                    --accent-color: {accent};
                    --accent-bg-color: {accent};
                    --accent-fg-color: {bg};
                }}
                window {{ font-family: "Adwaita Sans", "Inter", "DejaVu Sans", sans-serif; }}
                .dim-label, .subtitle {{ opacity: 0.8; }}
                .powered image {{ color: {accent}; }}
            """)
        current = aio.status()
        self.states = current["power"]
        if self.usb_dialog and not self.states["usb"]:
            self.usb_dialog.close()
        for name, (row, state) in self.rows.items():
            on = self.states[name]
            row.set_sensitive(on is not None)
            row.set_active(on is True)
            state.set_label({True: "On", False: "Off", None: "Unavailable"}[on])
            if on:
                row.add_css_class("powered")
            else:
                row.remove_css_class("powered")
        count = sum(v is True for v in self.states.values())
        self.summary.set_label(f"{count} on" if None not in self.states.values() else "Check hardware")
        self.rtc_status.set_label("Detected" if current["rtc"] else "Not detected")
        self.rtc.set_subtitle("PCF85063A" + (" · " + current["rtc"] if current["rtc"] else ""))
        return GLib.SOURCE_CONTINUE

    def changed(self, row, _prop, name):
        enabled = row.get_active()
        # A refresh may queue a notification until the current handler returns.
        # Only a change away from the last readback is a request from the user.
        if self.states[name] is None or self.states[name] == enabled:
            return
        if name == "usb" and not enabled:
            self.refresh()
            if not self.states["usb"] or self.usb_dialog:
                return
            dialog = Adw.AlertDialog(
                heading="Turn off internal USB?",
                body="This disconnects internal USB devices. Unmount storage and switch away from USB Wi-Fi first."
            )
            dialog.add_response("cancel", "Cancel")
            dialog.add_response("off", "Turn Off")
            dialog.set_close_response("cancel")
            dialog.set_default_response("cancel")
            dialog.set_response_appearance("off", Adw.ResponseAppearance.DESTRUCTIVE)
            dialog.connect("response", self.confirm_usb)
            self.usb_dialog = dialog
            dialog.present(self)
        else:
            self.change_power(name, enabled)

    def confirm_usb(self, _dialog, response):
        self.usb_dialog = None
        if response == "off":
            self.change_power("usb", False)

    def change_power(self, name, enabled):
        try:
            aio.set_power(name, enabled)
        except PermissionError:
            self.toasts.add_toast(Adw.Toast(title="Power control requires the uconsole-aio group"))
        except OSError:
            self.toasts.add_toast(Adw.Toast(title=f"Could not switch {ROWS[name][0]}"))
        self.refresh()


def activate(app):
    window = app.get_active_window() or Panel(app)
    window.present()


if __name__ == "__main__":
    application = Adw.Application(application_id="io.github.kelchm.UConsoleAccessories")
    application.connect("activate", activate)
    application.set_accels_for_action("window.close", ["<Control>q"])
    sys.exit(application.run(sys.argv))
