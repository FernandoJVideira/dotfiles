import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
  id: root
  WlrLayershell.layer: WlrLayer.Background
  exclusionMode: ExclusionMode.Ignore
  anchors { top: true; bottom: true; left: true; right: true }
  color: Skein.background

  readonly property string backgroundPath: Skein.home + "/.config/skein/current/background"
  property string fit: "cover"
  property bool changed: false

  Process {
    running: true
    command: ["bash", "-c", 'if test -f "$1"; then exec "$2"; fi',
              "wallpaper", root.backgroundPath, Skein.skeinPath + "/libexec/skein-wallpaper-fit"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (!root.changed && text.trim()) {
          root.fit = text.trim()
          wallpaper.source = "file://" + root.backgroundPath
        }
      }
    }
  }

  IpcHandler {
    target: "vmWallpaper"

    function clear(): void {
      root.changed = true
      wallpaper.source = ""
    }

    function refresh(mode: string): void {
      // The symlink changes, but its URL stays the same.
      clear()
      root.fit = mode
      wallpaper.source = "file://" + root.backgroundPath
    }

    function status(): string {
      return wallpaper.status === Image.Ready ? root.fit : "unloaded"
    }
  }

  Image {
    id: wallpaper
    anchors.fill: parent
    cache: false
    fillMode: root.fit === "contain" ? Image.PreserveAspectFit
            : root.fit === "fill" ? Image.Stretch
            : root.fit === "tile" ? Image.Tile : Image.PreserveAspectCrop
  }
}
