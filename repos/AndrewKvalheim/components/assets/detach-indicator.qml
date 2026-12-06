import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
  id: root
  property bool enabled: false

  IpcHandler {
    target: "indicator"

    function disable(): bool {
      const previous = root.enabled;
      root.enabled = false;
      return previous != root.enabled;
    }
    function enable(): bool {
      const previous = root.enabled;
      root.enabled = true;
      return previous != root.enabled;
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      aboveWindows: true
      anchors { left: true; right: true; top: true }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      focusable: false
      implicitHeight: 2
      mask: Region {}
      screen: modelData
      WlrLayershell.layer: WlrLayer.Overlay

      Rectangle {
        id: stripe

        anchors.fill: parent
        color: "#ff0000"
        opacity: root.enabled ? 1 : 0

        Behavior on opacity {
          OpacityAnimator {
            easing.type: Easing.InOutQuad
            duration: 1000
          }
        }
      }
    }
  }
}
