import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The season's icon, and a panel to pick season and photo. seasons.sh does the
// work and Service.qml the timing. The icon hides on themes without seasons.
BarWidget {
  id: root
  moduleName: "alessandroros.seasons"

  readonly property string script: decodeURIComponent(String(Qt.resolvedUrl("seasons.sh")).replace(/^file:\/\//, ""))
  readonly property var icons: ({ auto: "󰃭", winter: "󰜗", spring: "󰉊", summer: "󰖨", autumn: "󰲓" })
  readonly property var seasons: ["auto", "winter", "spring", "summer", "autumn"]

  // The shown season; empty when the theme has none
  property string season: ""
  property string choice: "auto"
  property string shownPhoto: ""
  property bool daily: true
  property var photos: []
  property bool failed: false
  property bool popupOpen: false
  // Requests made while another runs, the latest of each kind
  property var queued: []

  function close() { popupOpen = false }

  function refresh() { if (!stateProc.running) stateProc.running = true }

  function request(args) {
    if (actionProc.running) {
      queued = queued.filter(function(waiting) { return waiting[0] !== args[0] }).concat([args])
      return
    }
    failed = false
    actionProc.command = ["bash", script].concat(args)
    actionProc.running = true
  }

  function pickSeason(name) {
    choice = name
    queued = queued.filter(function(waiting) { return waiting[0] !== "photo" })
    request(["season", name])
  }

  function pickPhoto(file) {
    shownPhoto = file
    request(["photo", file])
  }

  // A theme's title is text, or texts by language code: exact language, its base, English, any
  function titleText(title, language) {
    if (!title || typeof title !== "object") return String(title || "")
    return String(title[language] || title[language.split("-")[0]] || title.en || title[Object.keys(title)[0]] || "")
  }

  function applyState(text) {
    var data
    try { data = JSON.parse(text) } catch (e) { return }
    if (!data) return
    season = seasons.indexOf(data.season) > 0 ? data.season : ""
    if (season === "" || !Array.isArray(data.photos)) return
    choice = seasons.indexOf(data.choice) >= 0 ? data.choice : "auto"
    shownPhoto = String(data.shown || "")
    daily = data.daily === true
    // Thumbnails are rebuilt only when the photos really changed
    var next = data.photos.slice(0, 60)
    if (JSON.stringify(next) !== JSON.stringify(photos)) photos = next
  }

  visible: season !== ""
  implicitWidth: visible ? button.implicitWidth : 0
  implicitHeight: button.implicitHeight
  onSeasonChanged: if (season === "") popupOpen = false
  onPopupOpenChanged: if (popupOpen) refresh()
  Component.onCompleted: refresh()

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  FileView {
    id: activeFile
    path: Quickshell.env("HOME") + "/.local/state/omarchy-seasons/active"
    watchChanges: true
    printErrors: false
    onFileChanged: { reload(); root.refresh() }
  }

  Process {
    id: stateProc
    command: ["bash", root.script, "state"]
    stdout: StdioCollector { onStreamFinished: root.applyState(text) }
    // The first run creates the watched file
    onExited: if (!activeFile.loaded) activeFile.reload()
  }

  Process {
    id: actionProc
    onExited: function(code) {
      root.failed = code !== 0
      if (root.queued.length > 0) {
        var next = root.queued[0]
        root.queued = root.queued.slice(1)
        root.request(next)
      } else {
        root.refresh()
      }
    }
  }

  // For a key binding: omarchy-shell alessandroros.seasons toggle
  IpcHandler {
    target: root.moduleName
    function toggle(): void { if (root.season !== "") root.popupOpen = !root.popupOpen }
    function next(): void { root.request(["next"]) }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.icons[root.season] || ""
    tooltipText: root.popupOpen ? "" : strings.t(root.season || "title")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.popupOpen = !root.popupOpen
      else if (mouseButton === Qt.RightButton) root.request(["next"])
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(640))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Flickable {
      anchors.fill: parent
      contentHeight: column.implicitHeight
      clip: contentHeight > height
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: column
        width: parent.width
        spacing: Style.space(12)

        Column {
          width: parent.width
          spacing: Style.space(2)

          Text {
            textFormat: Text.PlainText
            text: strings.t("title")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }
          Text {
            textFormat: Text.PlainText
            width: parent.width
            elide: Text.ElideRight
            text: root.failed ? strings.t("error")
              : root.choice === "auto" ? strings.t("followsCalendar").arg(strings.t(root.season).toLowerCase())
              : strings.t("fixed").arg(strings.t(root.choice).toLowerCase())
            color: root.failed ? Commons.Color.urgent : Commons.Color.popups.text
            opacity: root.failed ? 1 : 0.7
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
        }

        Row {
          id: tabs
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: root.seasons

            Button {
              required property string modelData
              width: (tabs.width - tabs.spacing * (root.seasons.length - 1)) / root.seasons.length
              iconText: root.icons[modelData]
              text: strings.t(modelData)
              selected: root.choice === modelData
              bordered: true
              horizontalPadding: Style.space(6)
              foreground: Commons.Color.popups.text
              onClicked: root.pickSeason(modelData)
            }
          }
        }

        Grid {
          id: grid
          width: parent.width
          columns: 3
          spacing: Style.space(8)

          Repeater {
            model: root.photos

            Item {
              id: tile
              required property var modelData
              readonly property bool current: modelData.file === root.shownPhoto
              width: (grid.width - grid.spacing * (grid.columns - 1)) / grid.columns
              height: Math.round(width * 9 / 16)

              SizedImage {
                anchors.fill: parent
                crop: true
                url: popup.visible ? Util.fileUrl(tile.modelData.path) : ""
              }

              Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: caption.implicitHeight + Style.space(14)
                gradient: Gradient {
                  GradientStop { position: 0; color: "transparent" }
                  GradientStop { position: 1; color: "#cc000000" }
                }
              }

              Text {
                id: caption
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Style.space(6) }
                textFormat: Text.PlainText
                text: root.titleText(tile.modelData.title, Commons.I18n.language)
                elide: Text.ElideRight
                color: "white"
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.width: tile.current ? Style.space(3) : tileMouse.containsMouse ? Style.space(1) : 0
                border.color: tile.current ? Commons.Color.accent : Commons.Color.popups.text
              }

              MouseArea {
                id: tileMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pickPhoto(tile.modelData.file)
              }
            }
          }
        }

        Button {
          iconText: root.daily ? "󰄲" : "󰄱"
          text: strings.t("daily")
          foreground: Commons.Color.popups.text
          onClicked: { root.daily = !root.daily; root.request(["daily", root.daily ? "on" : "off"]) }
        }
      }
    }
  }
}
