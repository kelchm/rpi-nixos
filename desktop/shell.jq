# Keep the center clock clear at the panel's 1024 logical pixels.
.bar.background = "opaque"
| .bar.layout.center = [{id: "omarchy.clock", format: "ddd h:mm:ss AP", formatAlt: "d MMMM yyyy"}]
| .bar.layout.centerEnd = []
| .bar.layout.right |= map(select(.id != "omarchy.camera" and .id != "omarchy.mv7plus" and .id != "omarchy.keyboard-layout"))
| .dock.visibility = "hidden"
| .dock.pinned = ["folio", "omarchy-browser", "omarchy-terminal", "io.github.kelchm.UConsoleAccessories", "omacalc"]
