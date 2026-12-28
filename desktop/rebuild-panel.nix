{ runCommand, nixarchy }:
# The pinned Nixarchy panel reserves an empty bar slot during a rebuild.
# Give the button and the popup heading the same state-specific glyph.
runCommand "handheld-rebuild-panel" { } ''
  mkdir "$out"
  cp -r ${nixarchy}/pkgs/rebuild-panel/. "$out/"
  cd "$out"
  substituteInPlace RebuildState.qml \
    --replace-fail 'property string state: "idle"' \
      'property string state: "idle"
  readonly property string statusIcon: state === "failed" ? "\uf071"
    : state === "succeeded" ? "\uf00c" : active ? "\uf021" : "\uf313"'
  substituteInPlace Panel.qml \
    --replace-fail '    text: ""' '    text: RebuildState.statusIcon' \
    --replace-fail '    active: RebuildState.active' '    active: RebuildState.active || root.settled'
  substituteInPlace RebuildView.qml \
    --replace-fail 'text: RebuildState.state === "running" ?' \
      'text: RebuildState.statusIcon + "  " + (RebuildState.state === "running" ?' \
    --replace-fail ': "Apply changes"' ': "Apply changes")'
''
