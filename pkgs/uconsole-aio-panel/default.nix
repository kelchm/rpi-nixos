{
  lib, stdenvNoCC, python3, gobject-introspection, wrapGAppsHook4, makeWrapper,
  gtk4, libadwaita, adwaita-icon-theme, makeDesktopItem, copyDesktopItems,
  desktop-file-utils, xvfb-run, makeFontsConf, adwaita-fonts,
  writeShellScript, runtimeShell, cage, wlr-randr, dbus, withConsole ? false,
}:
let
  python = python3.withPackages (p: [ p.pygobject3 ]);
  startPanel = writeShellScript "uconsole-aio-rotate" ''
    ${lib.getExe wlr-randr} --output "$1" --transform 270 --scale 1.25 || exit 1
    exec "$2"
  '';
  console = ''
    if [[ -z "''${SSH_CONNECTION:-}" && -t 0 && "$(tty)" =~ ^/dev/tty[0-9]+$ ]]; then
      for path in /sys/class/drm/card*-DSI-*; do
        [[ -r "$path/status" && $(cat "$path/status") = connected ]] || continue
        connector=''${path##*/}
        export WLR_DRM_DEVICES="/dev/dri/''${connector%%-*}"
        export WLR_RENDERER=pixman GSK_RENDERER=cairo UCONSOLE_AIO_KIOSK=1
        exec ${dbus}/bin/dbus-run-session -- ${lib.getExe cage} -s -- \
          ${startPanel} "''${connector#*-}" "$panel"
      done
    fi
  '';
in
stdenvNoCC.mkDerivation {
  pname = "uconsole-aio-panel";
  version = "1";
  dontUnpack = true;
  nativeBuildInputs = [ gobject-introspection wrapGAppsHook4 makeWrapper copyDesktopItems ];
  buildInputs = [ gtk4 libadwaita ];
  dontWrapGApps = true;
  desktopItems = [
    (makeDesktopItem {
      name = "io.github.kelchm.UConsoleAccessories";
      desktopName = "uConsole Accessories";
      genericName = "AIO V2 power controls";
      comment = "Switch internal USB, GPS, LoRa and RTL-SDR power";
      exec = "uconsole-aio-panel";
      icon = "uconsole-radio-symbolic";
      categories = [ "Settings" "HardwareSettings" ];
      keywords = [ "AIO" "USB" "GPS" "LoRa" "SDR" "HackerGadgets" ];
    })
  ];
  installPhase = ''
    runHook preInstall
    install -Dm644 ${./panel.py} "$out/share/uconsole-aio/panel.py"
    install -m644 ${../../modules/hardware/uconsole-cm5/aio-v2/aio.py} "$out/share/uconsole-aio/aio.py"
    install -Dm644 ${./uconsole-spectrum-symbolic.svg} \
      "$out/share/icons/hicolor/symbolic/apps/uconsole-spectrum-symbolic.svg"
    install -Dm644 ${./uconsole-radio-symbolic.svg} \
      "$out/share/icons/hicolor/symbolic/apps/uconsole-radio-symbolic.svg"
    mkdir -p "$out/bin" "$out/libexec"
    runHook postInstall
  '';
  preFixup = ''
    gappsWrapperArgs+=(--prefix XDG_DATA_DIRS : "$out/share:${adwaita-icon-theme}/share")
    makeWrapper ${python.interpreter} "$out/libexec/panel" \
      --add-flags "-sE $out/share/uconsole-aio/panel.py" "''${gappsWrapperArgs[@]}"
    cat > "$out/bin/uconsole-aio-panel" <<'LAUNCH'
    #!${runtimeShell}
    set -euo pipefail
    panel="@out@/libexec/panel"
    if [[ -n "''${WAYLAND_DISPLAY:-}" || -n "''${DISPLAY:-}" ]]; then
      exec "$panel"
    fi
    ${lib.optionalString withConsole console}
    echo "Open the panel in a graphical session${lib.optionalString withConsole " or from the built-in console"}. Over SSH use uconsole-aio status." >&2
    exit 1
    LAUNCH
    substituteInPlace "$out/bin/uconsole-aio-panel" --replace-fail @out@ "$out"
    chmod +x "$out/bin/uconsole-aio-panel"
  '';
  doInstallCheck = true;
  nativeInstallCheckInputs = [ desktop-file-utils dbus xvfb-run ];
  installCheckPhase = ''
    desktop-file-validate "$out"/share/applications/*.desktop
    export XDG_RUNTIME_DIR="$TMPDIR/run" HOME="$TMPDIR/home"
    mkdir -m 700 -p "$HOME" "$XDG_RUNTIME_DIR"
    export FONTCONFIG_FILE=${makeFontsConf { fontDirectories = [ adwaita-fonts ]; }}
    export GDK_BACKEND=x11 GSK_RENDERER=cairo GTK_A11Y=none
    makeWrapper ${python.interpreter} "$TMPDIR/check-panel" \
      --prefix PYTHONPATH : "$out/share/uconsole-aio" "''${gappsWrapperArgs[@]}"
    xvfb-run -a dbus-run-session --config-file=${dbus}/share/dbus-1/session.conf \
      -- "$TMPDIR/check-panel" ${./test_panel.py}
  '';
  meta = {
    description = "Graphical HackerGadgets AIO V2 accessory controls for uConsole";
    platforms = lib.platforms.linux;
    mainProgram = "uconsole-aio-panel";
  };
}
