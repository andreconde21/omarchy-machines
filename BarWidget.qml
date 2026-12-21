import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "andreconde.machines"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property var machines: []
  property bool popupOpen: false
  property string lastUpdated: ""
  property bool demo: false   // set by `omarchy agent look --set demo=true`

  readonly property string pluginDir: Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "").replace(/\/$/, "")
  readonly property int bgInterval: Math.max(15, Number(root.setting("interval", 60))) * 1000
  readonly property string glyph: String.fromCodePoint(0xF048B) // md-server

  function close() { popupOpen = false }

  function pct(used, total) { return total > 0 ? used / total : 0 }
  function gib(b) { return Commons.I18n.formatNumber(b / 1073741824, b >= 107374182400 ? 0 : 1) }
  function maxDisk(m) {
    var best = null
    var ds = m.disks || []
    for (var i = 0; i < ds.length; i++) if (!best || pct(ds[i].used, ds[i].total) > pct(best.used, best.total)) best = ds[i]
    return best
  }
  function uptime(s) {
    var d = Math.floor(s / 86400), h = Math.floor((s % 86400) / 3600)
    return d > 0 ? d + "d " + h + "h" : h + "h " + Math.floor((s % 3600) / 60) + "m"
  }
  function level(f) { return f >= 0.9 ? 2 : (f >= 0.75 ? 1 : 0) }
  function levelColor(l) { return l === 2 ? Commons.Color.urgent : (l === 1 ? Commons.Color.warning : Commons.Color.accent) }
  function machineLevel(m) {
    if (!m.ok) return 2
    var d = maxDisk(m)
    return Math.max(level(m.cpu / 100), level(pct(m.mem.used, m.mem.total)),
                    m.swap.total > 0 ? Math.min(1, level(pct(m.swap.used, m.swap.total))) : 0,
                    d ? level(pct(d.used, d.total)) : 0)
  }
  readonly property int alertCount: {
    var n = 0
    for (var i = 0; i < machines.length; i++) if (machineLevel(machines[i]) === 2) n++
    return n
  }

  function parse(raw) {
    try {
      var p = JSON.parse(String(raw || ""))
      if (Array.isArray(p)) { machines = p; lastUpdated = Qt.formatTime(new Date(), "HH:mm:ss") }
    } catch (e) { console.warn("andreconde.machines: bad state", e) }
  }
  function refresh() { if (!demo && !proc.running) proc.running = true }

  onDemoChanged: if (demo) machines = [
    { ok: true, name: "laptop", cpu: 34, cpus: 8, load: [2.1, 1.8, 1.5], uptime: 294000,
      mem: { total: 16e9, used: 12.9e9 }, swap: { total: 24e9, used: 9e9 }, disks: [{ mount: "/", total: 254e9, used: 185e9 }] },
    { ok: true, name: "build-server", cpu: 12, cpus: 16, load: [3.2, 3.0, 2.9], uptime: 2500000,
      mem: { total: 128e9, used: 118e9 }, swap: { total: 32e9, used: 2e9 }, disks: [{ mount: "/", total: 1.9e12, used: 1.1e12 }] },
    { ok: false, name: "db-prod", error: "unreachable" }
  ]

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    id: proc
    command: [root.pluginDir + "/state.sh"]
    running: false
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.parse(text) }
  }

  Timer {
    interval: root.popupOpen ? 5000 : root.bgInterval
    running: !root.demo
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
  onPopupOpenChanged: if (popupOpen) refresh()

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.alertCount > 0 ? root.glyph + " " + root.alertCount : root.glyph
    active: root.alertCount > 0
    tooltipText: root.alertCount > 0 ? strings.tn("tooltip.alerts", root.alertCount).arg(root.alertCount)
                                     : strings.t("tooltip.ok")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.refresh()
      else root.popupOpen = !root.popupOpen
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(560))
    contentHeight: popup.fittedContentHeight(column.implicitHeight, Style.space(1200))

    Flickable {
      anchors.fill: parent
      contentHeight: column.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: column
        width: parent.width
        spacing: Style.space(10)

        Item {
          width: parent.width
          implicitHeight: titleText.implicitHeight
          Text {
            id: titleText
            textFormat: Text.PlainText
            text: strings.t("title")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }
          Text {
            anchors.right: parent.right
            anchors.verticalCenter: titleText.verticalCenter
            textFormat: Text.PlainText
            text: root.lastUpdated === "" ? strings.t("loading") : strings.t("updated").arg(root.lastUpdated)
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        Repeater {
          model: root.machines
          delegate: Column {
            id: card
            required property var modelData
            readonly property var m: modelData
            readonly property var disk: root.maxDisk(m)
            width: column.width
            spacing: Style.space(4)

            Item {
              width: parent.width
              implicitHeight: nameText.implicitHeight
              Rectangle {
                id: dot
                width: Style.space(7); height: width; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: root.levelColor(root.machineLevel(card.m))
              }
              Text {
                id: nameText
                anchors.left: dot.right
                anchors.leftMargin: Style.space(6)
                textFormat: Text.PlainText
                text: String(card.m.name || "?")
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: true
              }
              Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: card.m.ok
                  ? strings.t("load").arg((card.m.load || []).map(function(v) { return Commons.I18n.formatNumber(v, 2) }).join(" "))
                    + " · " + strings.t("up").arg(root.uptime(card.m.uptime))
                  : strings.t("unreachable")
                color: card.m.ok ? Commons.Color.muted : Commons.Color.urgent
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }

            Grid {
              id: meters
              visible: card.m.ok
              width: parent.width
              columns: 2
              columnSpacing: Style.space(16)
              rowSpacing: Style.space(4)

              MeterRow {
                width: (meters.width - meters.columnSpacing) / 2
                visible: card.m.ok
                label: strings.t("cpu")
                fraction: (card.m.cpu || 0) / 100
                barColor: root.levelColor(root.level(fraction))
                detail: Commons.I18n.formatNumber(card.m.cpu || 0, 0) + "% · " + (card.m.cpus || 0) + "c"
              }
              MeterRow {
                width: (meters.width - meters.columnSpacing) / 2
                visible: card.m.ok
                label: strings.t("mem")
                fraction: card.m.ok ? root.pct(card.m.mem.used, card.m.mem.total) : 0
                barColor: root.levelColor(root.level(fraction))
                detail: card.m.ok ? root.gib(card.m.mem.used) + " / " + root.gib(card.m.mem.total) + " G" : ""
              }
              MeterRow {
                width: (meters.width - meters.columnSpacing) / 2
                visible: card.m.ok && card.m.swap.total > 0
                label: strings.t("swap")
                fraction: card.m.ok ? root.pct(card.m.swap.used, card.m.swap.total) : 0
                barColor: root.levelColor(root.level(fraction))
                detail: card.m.ok ? root.gib(card.m.swap.used) + " / " + root.gib(card.m.swap.total) + " G" : ""
              }
              MeterRow {
                width: (meters.width - meters.columnSpacing) / 2
                visible: card.m.ok && card.disk !== null
                label: strings.t("disk")
                fraction: card.disk ? root.pct(card.disk.used, card.disk.total) : 0
                barColor: root.levelColor(root.level(fraction))
                detail: card.disk ? root.gib(card.disk.used) + " / " + root.gib(card.disk.total) + " G" : ""
              }
            }
          }
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("hint")
          color: Commons.Color.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
