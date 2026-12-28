# Leave space for workspaces and wireless controls at 720 logical pixels.
.bar.background = "opaque"
| .bar.layout.centerBegin = []
| .bar.layout.center = [{id: "omarchy.clock", format: "HH:mm", formatAlt: "ddd d MMM"}]
| .bar.layout.centerEnd = []
| .bar.layout.right = [{id: "omarchy.bluetooth"}, {id: "omarchy.audio"}, {id: "omarchy.network"}, {id: "omarchy.power"}]
| .dock.visibility = "hidden"
| .dock.pinned = ["folio", "omarchy-browser", "omarchy-terminal", "omacalc"]
