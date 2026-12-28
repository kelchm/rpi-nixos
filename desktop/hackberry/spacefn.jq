# Reference profile for a Q20 already programmed with the SpaceFN preset.
# Matrix coordinates are row,col in q20.json. Never send a map to a device.
.layout[0][3][1] = "LT3(KC_SPACE)"
| .layout[3] = (.layout[0] | map(map(if . == -1 then . else "KC_TRNS" end)))
| .layout[3][0][1] = "KC_UP"
| .layout[3][6][1] = "KC_LEFT"
| .layout[3][0][3] = "KC_DOWN"
| .layout[3][4][3] = "KC_RIGHT"
| .layout[3][1][1] = "KC_HOME"
| .layout[3][1][3] = "KC_END"
| .layout[3][2][1] = "KC_F13"
| .layout[3][4][1] = "KC_F14"
| .tap_dance[3] = ["KC_NO","KC_NO","KC_NO","KC_NO",200]
| .names = ["Base", "123", "Sym", "SpaceFN"]
| .profile = "SpaceFN"
