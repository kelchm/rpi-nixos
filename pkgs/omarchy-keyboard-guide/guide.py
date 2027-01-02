"""Build a keyboard guide from a physical matrix, Vial layout and Hyprland metadata."""

import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys

HERE = Path(__file__).resolve().parent
LABELS = {
    "KC_CAPSLOCK": "Caps", "KC_ENTER": "Enter", "KC_ESCAPE": "Esc",
    "KC_LGUI": "Super", "KC_LALT": "Alt", "KC_LCTRL": "Ctrl", "KC_LSHIFT": "Shift",
    "KC_SPACE": "Space", "KC_TAB": "Tab", "KC_BSPACE": "Bksp", "KC_DELETE": "Del",
    "KC_BTN1": "Click", "KC_BTN2": "Right click", "KC_HOME": "Home", "KC_END": "End",
    "KC_PGUP": "PgUp", "KC_PGDOWN": "PgDn", "KC_UP": "↑", "KC_DOWN": "↓",
    "KC_LEFT": "←", "KC_RIGHT": "→", "KC_SLASH": "/", "KC_BSLASH": "\\",
    "KC_LBRACKET": "[", "KC_RBRACKET": "]", "KC_MINUS": "-", "KC_EQUAL": "=",
    "KC_SCOLON": ";", "KC_QUOTE": "'", "KC_DOT": ".", "KC_COMMA": ",",
    "KC_GRAVE": chr(96), "BL_INC": "Light +", "BL_DEC": "Light −", "BL_TOGG": "Light",
    "KC_NO": "—", "KC_TRNS": "▽", "RESET": "Reset",
}
SHIFTED = dict(zip("1234567890-=[]\\;',./" + chr(96), '!@#$%^&*()_+{}|:"<>?~'))
GESTURES = ("Tap", "Hold", "Double tap", "Tap + hold")


def read(path):
    with path.open(encoding="utf-8") as f:
        return json.load(f)


def hypr(query):
    try:
        raw = subprocess.check_output(["hyprctl", "-j", query], timeout=1,
                                      stderr=subprocess.DEVNULL)
        value = json.loads(raw)
        return value if isinstance(value, dict if query == "devices" else list) else None
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


XKB_NAMES = {
    "ENTER": "RETURN", "BSPACE": "BACKSPACE", "DOT": "PERIOD", "SCOLON": "SEMICOLON",
    "BSLASH": "BACKSLASH", "LBRACKET": "BRACKETLEFT", "RBRACKET": "BRACKETRIGHT",
    "QUOTE": "APOSTROPHE", "PGUP": "PRIOR", "PGDOWN": "NEXT",
}
# The Q20 profile uses the US XKB layout. Hyprland may identify a key by
# evdev code + 8 instead of its name (notably workspace and function keys).
XKB_CODES = {**dict(enumerate("1234567890", 10)), 20: "MINUS", 21: "EQUAL", 49: "GRAVE",
             **{i + 178: f"F{i}" for i in range(13, 25)}}


def shortcuts(binds):
    """Use descriptions only. A bind's argument may contain private commands."""
    result = {}
    for b in binds or []:
        if b.get("submap") or not b.get("description") or b.get("modmask") not in (0, 64):
            continue
        key = b.get("key", "").upper()
        code = b.get("keycode", 0)
        key = XKB_CODES.get(code, key)
        if key:
            result[b["modmask"], key] = b["description"]
    return result


def build(board, mapping, devices=None, binds=None):
    layers = mapping["layout"]
    rows = board["rows"]
    if not rows or not layers or not all(rows):
        raise ValueError("Empty keyboard")
    coords = {}
    widths = board.get("widths", {})
    for row in rows:
        for slot in row:
            width = widths.get(slot, 1)
            if type(width) not in (int, float) or not math.isfinite(width) or width <= 0:
                raise ValueError("Invalid key width")
            if not re.fullmatch(r"[0-9]+,[0-9]+", slot):
                raise ValueError("Invalid matrix position")
            r, c = map(int, slot.split(","))
            codes = [layer[r][c] for layer in layers]
            if not all(isinstance(k, str) for k in codes):
                raise ValueError("Incompatible Vial matrix")
            coords[slot] = codes

    names = mapping.get("names", board.get("names", []))
    labels = LABELS | board.get("labels", {})
    keyboards = devices.get("keyboards") if isinstance(devices, dict) else None
    keyboard = next((k for k in keyboards or [] if k.get("name") == board.get("device")), None)
    if keyboard and "altwin:swap_lalt_lwin" in keyboard.get("options", "").split(","):
        labels["KC_LALT"], labels["KC_LGUI"] = "Super", "Alt"
    actions = shortcuts(binds)

    def name(i):
        return names[i] if i < len(names) else f"L{i}"

    def label(code):
        if code in labels:
            return labels[code]
        m = re.fullmatch(r"LSFT\((KC_\w+)\)", code)
        if m:
            key = label(m[1])
            return SHIFTED.get(key, "⇧" + key)
        m = re.fullmatch(r"MO\((\d+)\)", code)
        if m:
            return name(int(m[1]))
        return code.removeprefix("KC_")

    def describe(code):
        # Keep the tap key for shortcut lookup even on dual-role keys.
        if m := re.fullmatch(r"LT(\d+)\((KC_\w+)\)", code):
            hint = "Hold for " + name(int(m[1]))
            return m[2], hint, hint
        if m := re.fullmatch(r"TD\((\d+)\)", code):
            entries = mapping.get("tap_dance") or []
            idx = int(m[1])
            if idx < len(entries) and isinstance(entries[idx], list) and len(entries[idx]) >= 4:
                entry = entries[idx]
                parts = [verb + " " + label(k) for verb, k in zip(GESTURES, entry[:4])
                         if k not in ("KC_NO", "KC_TRNS")]
                hint = "" if entry[1] in ("KC_NO", "KC_TRNS") else "Hold " + label(entry[1])
                return entry[0], " · ".join(parts), hint
        if re.fullmatch(r"MO\(\d+\)", code):
            return code, "Hold for " + label(code), "Hold"
        return code, "", ""

    def key(slot, i):
        codes = coords[slot]
        raw = codes[i]
        inherited = raw == "KC_TRNS"
        tap, detail, hint = describe(codes[0] if inherited else raw)
        title = label(tap)
        base = label(describe(codes[0])[0])
        symbol = tap.removeprefix("KC_")
        symbol = XKB_NAMES.get(symbol, symbol)
        action = actions.get((0, symbol), "")
        combo = actions.get((64, symbol), "")
        if combo:
            detail = " · ".join(filter(None, (detail, "Super + " + title + "  " + combo)))
        return dict(title=title, base=base, detail=detail, action=action, hint=hint,
                    width=widths.get(slot, 1), inherited=inherited,
                    code=raw, slot=slot)

    tabs = []
    for i in range(len(layers)):
        if i and all(c[i] in ("KC_NO", "KC_TRNS") for c in coords.values()):
            continue
        activators = [label(describe(c[0])[0]) for c in coords.values()
                      if c[0] == f"MO({i})" or c[0].startswith(f"LT{i}(")]
        tabs.append(dict(name=name(i), hold=activators,
                         rows=[[key(slot, i) for slot in row] for row in rows]))
    return dict(board=board["name"], desktop=keyboard is not None, tabs=tabs)


def main():
    user = Path(os.getenv("XDG_CONFIG_HOME") or Path.home() / ".config") / "handheld-keys"
    # A standalone installation has no packaged preset. Look up each file
    # independently so a local Vial export can also reuse an installed board.
    board_path = user / "board.json"
    board = read(board_path if board_path.is_file() else HERE / "board.json")
    local = user / "layout.vil"
    path = local if local.is_file() else HERE / "layout.json"
    mapping = read(path)
    if sys.argv[1:] == ["--check"]:
        build(board, mapping)
        return
    data = build(board, mapping, hypr("devices"), hypr("binds"))
    data["source"] = "Local Vial" if path == local else mapping.get("profile", "Preset")
    print(json.dumps(data))


if __name__ == "__main__":
    try:
        main()
    except FileNotFoundError:
        print("Add board.json and layout.vil to your handheld-keys configuration directory.", file=sys.stderr)
        sys.exit(2)
    except (KeyError, IndexError, OSError, TypeError, ValueError, AttributeError):
        sys.exit("Check board.json and the Vial layout matrix.")
