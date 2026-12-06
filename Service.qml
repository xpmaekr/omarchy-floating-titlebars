import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

Item {
  id: root

  // Injected by omarchy-shell.
  property var shell: null

  // The bash script is the single implementation: it flips the state file,
  // reloads Hyprland and notifies. This service exposes it to the shell and
  // re-applies the saved state when the shell (re)starts after Hyprland.
  readonly property string scriptPath: Qt.resolvedUrl("scripts/toggle-titlebars").toString().replace("file://", "")

  Process { id: toggleProc; command: ["bash", root.scriptPath] }
  Process {
    id: applyProc
    command: ["bash", "-c", "f=\"${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/floating-titlebars\"; [ -f \"$f\" ] && hyprctl reload >/dev/null 2>&1 || true"]
  }

  function toggle() {
    toggleProc.running = true
  }

  // Re-apply the saved state when the shell starts (e.g. after a crash or
  // `omarchy restart shell`), in case the Hyprland-side boot block is absent.
  Component.onCompleted: applyProc.running = true
}
