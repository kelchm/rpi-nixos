"""Exercise the Q20 presets and the standalone Omarchy plugin."""
import json
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

stock, spacefn, standalone = map(Path, sys.argv[1:])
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

# A standalone plugin has no preset. Check local file precedence without
# assuming a live compositor or reading the tester's home directory.
assert {p.name for p in standalone.iterdir()} == {"manifest.json", "Guide.qml", "GuideButton.qml", "guide.py"}
with tempfile.TemporaryDirectory() as home:
    config = Path(home) / "local config"
    user = config / "handheld-keys"
    user.mkdir(parents=True)
    env = {"HOME": home, "XDG_CONFIG_HOME": str(config), "PATH": home}

    def run(plugin, *args, status=0):
        result = subprocess.run([sys.executable, "-I", plugin / "guide.py", *args],
                                env=env, capture_output=True, text=True)
        assert result.returncode == status, result.stderr
        return result.stdout

    run(standalone, "--check", status=2)
    (user / "layout.vil").write_text(json.dumps(personal))
    assert json.loads(run(stock))["source"] == "Local Vial"
    run(standalone, status=2)
    (user / "board.json").write_text(json.dumps(tiny))
    (user / "layout.vil").write_text(json.dumps(dict(custom, macro=["private macro"])))
    run(standalone, "--check")
    result = run(standalone)
    assert "private macro" not in result and json.loads(result)["tabs"] == other
    assert run(stock) == result
    (user / "layout.vil").write_text("invalid")
    run(stock, "--check", status=1)
