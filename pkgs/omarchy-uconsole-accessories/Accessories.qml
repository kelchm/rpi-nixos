import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

Panel {
  id: root
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  property var snapshot: null
  property string error: ""
  property int cursor: 0
  property bool confirming: false
  property var queued: []
  readonly property string icon: Model.iconFor(setting("icon", "radio"))

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function chooseIcon() {
    if (picker.running || confirming) return
    if (opened) close()
    picker.running = true
  }

  Process {
    id: picker
    readonly property var presets: Object.keys(Model.icons)
    readonly property var labels: presets.map(key => strings.t("icon." + key))
    command: ["omarchy-menu-select", strings.t("icon.title")]
      .concat(presets.map((key, i) => Model.icons[key] + "\t" + labels[i]))
    stdout: StdioCollector { id: choice; waitForEnd: true }
    onExited: function(code) {
      const index = labels.indexOf(choice.text.trim())
      if (code === 0 && index >= 0)
        Quickshell.execDetached(["omarchy-bar", "set", root.moduleName, "icon", presets[index]])
    }
  }

  function run(args) {
    if (command.running) {
      // Polls can wait for the next timer tick. Remember explicit requests
      // while either a read or a write is in flight.
      if (args.length === 2) Model.enqueue(queued, args)
      return
    }
    command.writing = args.length === 2
    command.command = ["timeout", "4s", "uconsole-aio"].concat(args, ["--json"])
    command.running = true
  }

  function activate(name, confirmed) {
    const action = Model.request(snapshot, name, confirmed)
    if (!action) return
    if (action[0] === "confirm") {
      confirming = true
      return
    }
    confirming = false
    error = ""
    run(action)
  }

  onOpenedChanged: {
    confirming = false
    queued = []
    cursor = 0
    if (opened) {
      snapshot = null
      error = ""
      run(["status"])
    }
  }

  // The closed widget does no background work. An open one also follows
  // changes from an SSH terminal or another front end.
  Timer {
    interval: 1500
    repeat: true
    running: root.opened
    onTriggered: root.run(["status"])
  }

  Process {
    id: command
    property bool writing: false
    stdout: StdioCollector { id: output; waitForEnd: true }
    onExited: function(code) {
      // Quickshell finishes its stdout collector before emitting exited.
      const next = code === 0 ? Model.read(output.text) : null
      if (next || !writing) root.snapshot = next
      if (!next) {
        root.error = strings.t(writing ? "writeFailed" : "readFailed")
        root.queued = []
        // A failed write can still have changed the regulator. Recheck
        // immediately, keeping the last verified state until the read ends.
        if (writing) Qt.callLater(function() { if (root.opened) root.run(["status"]) })
      } else if (writing || root.error === strings.t("readFailed")) {
        root.error = ""
      }
      if (!next || next.power.usb !== true) root.confirming = false
      if (next && root.opened) {
        const pending = Model.nextWrite(root.queued, next)
        if (pending) root.run(pending)
      }
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.icon
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.toggle()
      else if (mouseButton === Qt.RightButton) root.chooseIcon()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(360))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: Item {
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      focus: true
      Keys.onPressed: function(event) {
        event.accepted = true
        if (root.confirming) {
          if (!event.isAutoRepeat) confirm.handleKey(event)
          return
        }
        const n = Model.outputs.length
        if (event.key === Qt.Key_Escape) root.close()
        else if (event.key === Qt.Key_I && !event.isAutoRepeat) root.chooseIcon()
        else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
          root.switchPanel(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1)
        else if (event.key === Qt.Key_Down || event.text === "j")
          root.cursor = (root.cursor + 1) % n
        else if (event.key === Qt.Key_Up || event.text === "k")
          root.cursor = (root.cursor + n - 1) % n
        else if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
          if (!event.isAutoRepeat) root.activate(Model.outputs[root.cursor], false)
        } else event.accepted = false
      }

      Flickable {
        id: scroll
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: column.implicitHeight
        interactive: contentHeight > height
        Column {
          id: column
          width: scroll.width
          spacing: Style.space(8)
          PanelHero {
            iconComponent: Component {
              Text {
                textFormat: Text.PlainText
                text: root.icon
                color: Commons.Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.display
              }
            }
            title: strings.t("title")
            meta: "HackerGadgets AIO V2"
            detail: !root.snapshot ? (root.error ? "" : strings.t("loading"))
              : !root.snapshot.available ? strings.t("unavailable")
              : root.snapshot.count ? strings.t("on").arg(root.snapshot.count) : strings.t("off")
            foreground: Commons.Color.popups.text
          }
          Repeater {
            model: Model.outputs
            Toggle {
              required property string modelData
              required property int index
              readonly property var power: root.snapshot ? root.snapshot.power[modelData] : null
              width: column.width
              label: strings.t(modelData)
              description: enabled ? strings.t(modelData + ".detail") : strings.t("unavailable")
              checked: power === true
              enabled: typeof power === "boolean"
              opacity: enabled ? 1 : 0.55
              foreground: Commons.Color.popups.text
              hasCursor: root.cursor === index && !root.confirming
              onHovered: function(over) { if (over) root.cursor = index }
              onClicked: root.activate(modelData, false)
              onHasCursorChanged: {
                if (!hasCursor) return
                if (y < scroll.contentY) scroll.contentY = y
                else if (y + height > scroll.contentY + scroll.height)
                  scroll.contentY = y + height - scroll.height
              }
            }
          }
          PanelSeparator {}
          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.error || (strings.t("clock") + "    " +
              (root.snapshot && root.snapshot.rtc ? "PCF85063A · " + root.snapshot.rtc : strings.t("missing")))
            color: root.error ? Commons.Color.urgent : Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            wrapMode: Text.WordWrap
          }
        }
      }
      ConfirmDialog {
        id: confirm
        anchors.fill: parent
        opened: root.confirming
        onOpenedChanged: if (opened) selectedIndex = 0
        message: strings.t("usb.question")
        cancelText: strings.t("cancel")
        confirmText: strings.t("turnOff")
        onCanceled: root.confirming = false
        onConfirmed: root.activate("usb", true)
      }
    }
  }
}
