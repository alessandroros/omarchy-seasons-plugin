import QtQuick
import Quickshell
import Quickshell.Io

// Keeps the wallpaper in season without anything to install besides the
// plugin: on start, when the theme changes, and on a new day.
Item {
  id: root

  property var shell: null
  property var manifest: null

  readonly property string script: decodeURIComponent(String(Qt.resolvedUrl("seasons.sh")).replace(/^file:\/\//, ""))
  property string syncedDay: ""
  property bool again: false

  // A new day starts at six: nobody's morning begins at midnight
  function day() {
    var now = new Date(Date.now() - 6 * 3600 * 1000)
    return now.getFullYear() + "-" + now.getMonth() + "-" + now.getDate()
  }

  function sync() {
    if (process.running) { again = true; return }
    syncedDay = day()
    process.running = true
  }

  Process {
    id: process
    command: ["bash", root.script, "sync"]
    onExited: if (root.again) { root.again = false; root.sync() }
  }

  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme.name"
    watchChanges: true
    onFileChanged: reload()
    // Lets the theme's own transition finish first
    onLoaded: settle.restart()
  }

  Timer { id: settle; interval: 1500; onTriggered: root.sync() }

  // Compares two dates; the script runs only when the day has changed. A
  // timer to the exact hour would run late after the computer slept.
  Timer {
    interval: 5 * 60 * 1000
    running: true
    repeat: true
    onTriggered: if (root.day() !== root.syncedDay) root.sync()
  }
}
