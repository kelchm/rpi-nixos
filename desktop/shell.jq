# Keep the center clock clear at the panel's 1024 logical pixels.
.bar.background = "opaque"
| .bar.layout.center = [{id: "omarchy.clock", format: "ddd h:mm:ss AP", formatAlt: "d MMMM yyyy"}]
| .bar.layout.centerEnd = []
| .bar.layout.right |= map(select(.id != "omarchy.camera" and .id != "omarchy.mv7plus" and .id != "omarchy.keyboard-layout"))
| .bar.layout.right |= map(if $aioV2 and .id == "omarchy.bluetooth" then {id: "uconsole.accessories"}, . else . end)
| .dock.visibility = "hidden"
| .dock.pinned = ["folio", "omarchy-browser", "omarchy-terminal", "omacalc"]
