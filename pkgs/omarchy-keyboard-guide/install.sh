#!/usr/bin/env bash
# Install the runtime only. Keep layouts and macros in the user's config.
set -euo pipefail
if (( $# )); then
  echo "Usage: $0"
  exit 1
fi
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
plugins="$HOME/.config/omarchy/plugins"
target="$plugins/handheld.keys"

command -v omarchy-shell >/dev/null || { echo "Install from an Omarchy session." >&2; exit 1; }
python3 -I -c 'import sys; sys.exit(0 if sys.version_info >= (3, 9) else "Python 3.9 or newer is required.")'
omarchy plugin validate .
mkdir -p "$plugins"
if ! mkdir "$target"; then
  echo "Cannot create $target. Leave any existing installation in place or remove it before installing again." >&2
  exit 1
fi
install -m 644 Guide.qml GuideButton.qml guide.py manifest.json "$target/"
omarchy-shell shell rescanPlugins
# The shell starts its manifest scan asynchronously. Wait for the new entry
# just as Omarchy does when adding a plugin from Git.
for ((attempt = 0; attempt < 40; attempt++)); do
  if omarchy-shell shell listPlugins | jq -e 'any(.[]; .id == "handheld.keys")' >/dev/null; then
    omarchy plugin enable handheld.keys --section right
    exit 0
  fi
  sleep 0.05
done
echo "Files installed. Once the shell finishes scanning, run: omarchy plugin enable handheld.keys --section right" >&2
exit 1
