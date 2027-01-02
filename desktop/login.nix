{ pkgs }:
let
  # Keep stdin and the controlling VT for greetd and UWSM. Between the two
  # compositors the kernel can display anything left in tty1's text buffer.
  launch = pkgs.writeShellScript "omarchy-graphical-launch" ''
    set -eu
    tag=$1
    shift
    if [[ -t 1 ]]; then
      printf '\033[2J\033[3J\033[H\033[?25l'
    fi
    exec ${pkgs.systemd}/bin/systemd-cat --identifier="$tag" -- "$@"
  '';
in
''
  ui="$out/share/omarchy/default/splash/ui"
  substituteInPlace "$out/libexec/nixarchy-greetd" \
    --replace-fail 'exec ${pkgs.hyprland}/bin/Hyprland' \
      'exec ${launch} omarchy-greeter ${pkgs.hyprland}/bin/Hyprland'
  substituteInPlace "$ui/greeter.qml" \
    --replace-fail 'session: [Quickshell.env("OMARCHY_GREETER_SESSION")' \
      'session: ["${launch}", "omarchy-session", Quickshell.env("OMARCHY_GREETER_SESSION")'

  # Nixarchy publishes the theme's regular colors for greetd. Match these
  # both before the first publication (Tokyo Night) and after login.
  substituteInPlace "$ui/SplashColors.qml" \
    --replace-fail 'accent: "#a8cd76"' 'accent: "#7aa2f7"' \
    --replace-fail 'foreground: "#c0caf5"' 'foreground: "#a9b1d6"'
  substituteInPlace "$out/share/omarchy/shell/startup-cover.qml" \
    --replace-fail Commons.Color.splashAccent Commons.Color.accent \
    --replace-fail Commons.Color.splashBackground Commons.Color.background \
    --replace-fail Commons.Color.splashForeground Commons.Color.foreground

  # The boot screen appears before the disk with the user's theme is open.
  # Bake the same two colors into its artwork.
  boot="$out/share/plymouth/themes/omarchy"
  tint() {
    ${pkgs.imagemagick}/bin/mogrify -define png:format=png32 -fill "$1" -colorize 100 "''${@:2}"
  }
  tint '#7aa2f7' "$boot"/{logo,progress_bar,frame-*}.png
  tint '#a9b1d6' "$boot"/{lock,bullet}.png

  # Switching VTs can leave the exclusive layer without a keyboard. Remap
  # the surface on return so Hyprland gives it a fresh keyboard focus.
  # Linux notifies watchers of tty0/active on a foreground VT change.
  substituteInPlace "$ui/greeter.qml" --replace-fail '    Splash {' \
    '    Splash {
      readonly property string activeVt: currentVt.text().trim()
      readonly property string myVt: "tty" + (Quickshell.env("XDG_VTNR") || "1")
      visible: !activeVt || activeVt === myVt
      onVisibleChanged: if (!visible) {
        password.revealHeld = false
        password.revealed = false
        password.clear()
      }
      FileView {
        id: currentVt
        path: "/sys/class/tty/tty0/active"
        watchChanges: true
        preload: true
        blockLoading: true
        onFileChanged: reload()
      }'
''
