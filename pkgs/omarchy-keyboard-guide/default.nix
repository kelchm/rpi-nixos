{ lib, runCommand, jq, python3, board ? null, layout ? null }:
# Public presets are optional. Personal Vial exports stay outside the store.
runCommand "omarchy-keyboard-guide" { } ''
  mkdir "$out"
  cp ${./Guide.qml} "$out/Guide.qml"
  cp ${./GuideButton.qml} "$out/GuideButton.qml"
  cp ${./guide.py} "$out/guide.py"
  cp ${./manifest.json} "$out/manifest.json"
  ${lib.optionalString (board != null) ''
    cp ${board} "$out/board.json"
  ''}
  ${lib.optionalString (layout != null) ''
    ${jq}/bin/jq '{layout, tap_dance} + (if .names then {names} else {} end) + {profile: (.profile // "Preset")}' ${layout} > "$out/layout.json"
  ''}
  ${lib.optionalString (board != null && layout != null) ''
    XDG_CONFIG_HOME="$TMPDIR" ${python3}/bin/python3 -I "$out/guide.py" --check
  ''}
''
