import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  property var shell: null
  property var manifest: null
  property bool opened: false
  property var guide: null
  property int page: 0
  property var selected: null
  property string error: ""
  readonly property var activePage: guide ? guide.tabs[page] : null
  readonly property color ink: Commons.Color.menu.text

  function change(index) {
    if (!guide) return
    selected = null
    page = (index + guide.tabs.length) % guide.tabs.length
  }

  function open(payload) {
    if (opened) return
    guide = null
    page = 0
    selected = null
    error = ""
    opened = true
    reader.running = true
  }

  function close() {
    opened = false
    reader.running = false
  }

  function dismiss() {
    if (shell) shell.hide(manifest.id)
    else close()
  }

  Process {
    id: reader
    command: ["python3", "-I", decodeURIComponent(Qt.resolvedUrl("guide.py").toString().replace(/^file:\/\//, ""))]
    stdout: StdioCollector { id: output; waitForEnd: true }
    onExited: function(code) {
      if (!root.opened) return
      if (code === 0) {
        try { root.guide = JSON.parse(output.text); return } catch (_) {}
      }
      if (code === 2) {
        const config = Quickshell.env("XDG_CONFIG_HOME")
        const base = !config || config === Quickshell.env("HOME") + "/.config" ? "~/.config" : config
        root.error = "Save board.json and your Vial export (layout.vil) in\n"
          + base + "/handheld-keys, then reopen the guide."
        return
      }
      root.error = "Cannot load the keyboard. Check board.json and layout.vil."
    }
  }

  component Label: Text {
    color: root.ink
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
  }

  // Use the same surface and insets as the Omarchy keybindings menu.
  // Its unfiltered list occupies 528 logical pixels including the header.
  OverlayWindow {
    id: panel
    // Map only once the key grid and its real labels are available.
    shown: root.opened && (!!root.activePage || root.error.length > 0)
    onShownChanged: if (shown) Qt.callLater(() => view.forceActiveFocus())
    WlrLayershell.namespace: "handheld-keys"

    Rectangle { anchors.fill: parent; color: Commons.Color.menu.scrim }
    MouseArea { anchors.fill: parent; onClicked: root.dismiss() }

    BorderSurface {
      id: card
      anchors.centerIn: parent
      // Keep the full shortcut sheet for the five-row Q20. A small pad
      // or setup message needs only enough room for its own contents.
      readonly property bool compact: (root.activePage?.rows.length ?? 0) < 5
      width: Math.min(Style.space(root.error ? 500 : 800), panel.width - 2 * Style.gapsOut)
      height: Math.min(Style.space(528), panel.height - 2 * Style.gapsOut,
                       compact ? stack.implicitHeight + 2 * padding : Infinity)
      radius: Style.cornerRadius
      color: Commons.Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
      padding: Style.spacing.panelPadding

      MouseArea { anchors.fill: parent }
      Flickable {
        id: view
        anchors.fill: parent
        anchors.margins: card.padding
        implicitHeight: stack.implicitHeight
        contentHeight: stack.implicitHeight
        contentWidth: width
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        interactive: contentHeight > height
        focus: true
        Keys.onPressed: function(event) {
          event.accepted = true
          if (event.key === Qt.Key_Escape) root.dismiss()
          else if (event.key === Qt.Key_Tab) root.change(root.page + (event.modifiers & Qt.ShiftModifier ? -1 : 1))
          else if (event.key === Qt.Key_Right) root.change(root.page + 1)
          else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) root.change(root.page - 1)
          else if (event.key === Qt.Key_Down) contentY = Math.max(0, Math.min(contentHeight - height, contentY + 48))
          else if (event.key === Qt.Key_Up) contentY = Math.max(0, contentY - 48)
          else event.accepted = false
        }

        Column {
          id: stack
          width: view.width
          spacing: Style.space(10)
          Row {
            width: parent.width
            Label {
              width: parent.width * 0.52
              text: root.guide ? root.guide.board : "Keyboard guide"
              font.bold: true
            }
            Label {
              width: parent.width * 0.48
              opacity: 0.75
              horizontalAlignment: Text.AlignRight
              text: !root.guide ? "Esc close" : root.guide.source + (root.guide.desktop ? "  ·  Desktop" : "  ·  Firmware")
            }
          }
          Flow {
            id: tabs
            width: parent.width
            spacing: Style.space(5)
            Repeater {
              model: root.guide ? root.guide.tabs : []
              delegate: Rectangle {
                required property int index
                required property var modelData
                readonly property bool active: root.page === index
                width: Math.max(Style.space(74), Math.floor((tabs.width + tabs.spacing) / Math.max(1, (root.guide?.tabs.length ?? 1))) - tabs.spacing)
                height: Style.space(40)
                radius: Style.space(5)
                color: Qt.alpha(active ? Commons.Color.accent : root.ink, active ? 0.20 : 0.06)
                border.color: active ? Commons.Color.accent : "transparent"
                Label {
                  anchors.centerIn: parent
                  width: parent.width - 6
                  horizontalAlignment: Text.AlignHCenter
                  color: parent.active ? Commons.Color.accent : root.ink
                  text: parent.modelData.name
                }
                MouseArea { anchors.fill: parent; onClicked: root.change(parent.index) }
              }
            }
          }
          Column {
            width: parent.width
            spacing: Style.space(5)
            Repeater {
              model: root.activePage ? root.activePage.rows : []
              delegate: Row {
                id: line
                required property var modelData
                width: stack.width
                spacing: Style.space(5)
                readonly property real unit: (width - (modelData.length - 1) * spacing)
                  / modelData.reduce((n, k) => n + k.width, 0)
                Repeater {
                  model: line.modelData
                  delegate: Rectangle {
                    id: keycap
                    required property var modelData
                    readonly property bool chosen: root.selected?.slot === modelData.slot
                    width: Math.max(1, Math.floor(line.unit * modelData.width))
                    height: Style.space(62)
                    radius: Style.space(6)
                    color: Qt.alpha(chosen ? Commons.Color.accent : root.ink, chosen ? 0.18 : 0.065)
                    border.color: chosen ? Commons.Color.accent : Qt.alpha(root.ink, 0.13)
                    opacity: modelData.inherited || modelData.code === "KC_NO" ? 0.55 : 1
                    Column {
                      anchors.centerIn: parent
                      width: parent.width - 6
                      spacing: 2
                      Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Style.space(18)
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: Style.space(10)
                        font.bold: true
                        color: keycap.modelData.action || (root.page > 0 && !keycap.modelData.inherited && keycap.modelData.code !== "KC_NO")
                          ? Commons.Color.accent : root.ink
                        text: keycap.modelData.title
                      }
                      Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Style.space(12)
                        opacity: 0.88
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: Style.space(9)
                        text: root.page ? keycap.modelData.base : keycap.modelData.hint
                        visible: text.length > 0
                      }
                    }
                    MouseArea {
                      anchors.fill: parent
                      onClicked: root.selected = keycap.chosen ? null : keycap.modelData
                    }
                  }
                }
              }
            }
          }
          PanelSeparator {}
          Label {
            width: parent.width
            height: Math.max(Style.space(50), implicitHeight)
            wrapMode: Text.Wrap
            text: {
              if (!root.activePage) return root.error
              const k = root.selected
              if (k) return [k.title, k.action, k.detail, k.code].filter(Boolean).join("  ·  ")
              const hold = root.activePage.hold
              return (hold.length ? "Hold " + hold.join(" or ") + " for this layer.  " : "")
                + "Tap a key for details.  ← → layers  ·  Esc close"
            }
          }
        }
      }
    }
  }
}
