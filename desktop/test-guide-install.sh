# Exercise Omarchy's real validator, catalog and enable command. Only the
# shell IPC is simulated. The first listing still predates the rescan.
set -euo pipefail
export HOME="$TMPDIR/empty home"
export OMARCHY_PATH="$1"
mkdir -p "$HOME"
omarchy() {
  local command=$2
  shift 2
  bash "$OMARCHY_PATH/bin/omarchy-plugin-$command" "$@"
}
omarchy-plugin-catalog() { bash "$OMARCHY_PATH/bin/omarchy-plugin-catalog"; }
omarchy-shell() {
  case "$*" in
    "shell rescanPlugins") touch "$HOME/rescanned" ;;
    "shell listPlugins")
      test -e "$HOME/rescanned" || return 1
      if test -e "$HOME/scanned"; then
        omarchy-plugin-catalog
      else
        touch "$HOME/scanned"
        echo '[]'
      fi ;;
    'shell enablePlugin handheld.keys {"section":"right"}')
      if test -e "$HOME/scanned"; then echo ok; else echo unknown; fi ;;
    *) return 1 ;;
  esac
}
export -f omarchy omarchy-shell omarchy-plugin-catalog

bash "$2/install.sh"
target="$HOME/.config/omarchy/plugins/handheld.keys"
diff -r "$3" "$target"
echo "local edit" > "$target/Guide.qml"
if bash "$2/install.sh" 2>/dev/null; then exit 1; fi
grep -qx 'local edit' "$target/Guide.qml"
