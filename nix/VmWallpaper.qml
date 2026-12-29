import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
  WlrLayershell.layer: WlrLayer.Background
  exclusionMode: ExclusionMode.Ignore
  anchors { top: true; bottom: true; left: true; right: true }

  Image {
    anchors.fill: parent
    source: "file://" + Skein.home + "/.config/skein/current/background"
    fillMode: Image.PreserveAspectCrop
  }
}
