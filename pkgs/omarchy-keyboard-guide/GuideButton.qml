import QtQuick
import qs.Ui

BarWidget {
  id: root
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰌌"
    tooltipText: "Keyboard guide"
    onPressed: root.bar.shell.toggle("handheld.keys", "{}")
  }
}
