"""Run against both packaged guide directories with Python 3."""
import json
from pathlib import Path
import runpy
import sys

stock, spacefn = map(Path, sys.argv[1:])
build = runpy.run_path(str(stock / "guide.py"))["build"]
board = json.loads((stock / "board.json").read_text())
layout = json.loads((stock / "layout.json").read_text())
personal = json.loads((spacefn / "layout.json").read_text())
assert "macro" not in layout and "macro" not in personal

devices = {"keyboards": [{"name": board["device"], "options": "altwin:swap_lalt_lwin"}]}
binds = [
    {"keycode": 191, "modmask": 0, "description": "Previous workspace"},
    {"keycode": 192, "modmask": 0, "description": "Next workspace"},
    {"key": "SPACE", "modmask": 64, "description": "Menu", "arg": "private command"},
    {"keycode": 10, "modmask": 64, "description": "Workspace one"},
]
factory = build(board, layout)["tabs"]
assert len(factory) == 3 and factory[0]["rows"][-1][1]["title"] == "Alt"
assert factory[0]["rows"][-1][2]["hint"] == ""
assert factory[2]["rows"][1][4]["title"] == "["
tabs = build(board, personal, devices, binds)["tabs"]
assert len(tabs) == 4 and tabs[3]["hold"] == ["Space"]
assert tabs[0]["rows"][-1][1]["title"] == "Super"
assert "Menu" in tabs[0]["rows"][-1][2]["detail"]
assert "Workspace one" in tabs[1]["rows"][1][1]["detail"]
assert "private command" not in json.dumps(tabs)
assert tabs[3]["rows"][1][1]["title"] == "↑"
assert [k["action"] for k in tabs[3]["rows"][-1] if k["action"]] == [
    "Previous workspace", "Next workspace"
]
assert tabs[0]["rows"][0][3]["hint"] == "Hold F4"

# A different geometry, a missing tap dance and a sparse layer.
tiny = {"name": "Test", "rows": [["0,1", "0,0"]], "labels": {"CUSTOM": "Any"}}
custom = {"layout": [[["CUSTOM", "TD(0)"]], [["KC_NO", "KC_TRNS"]]]}
other = build(tiny, custom)["tabs"]
assert len(other) == 1
assert [k["title"] for k in other[0]["rows"][0]] == ["TD(0)", "Any"]
for width in (-1, 0, "2", False):
    try:
        build(dict(tiny, widths={"0,0": width}), custom)
    except ValueError:
        continue
    raise AssertionError("Invalid width accepted")
