import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "phone-edge.hub"

  property bool opened: false
  property int selectedRow: 0
  property var snapshot: null
  property string actionError: ""
  property string pendingAction: ""

  readonly property color foreground: Commons.Color.popups.text
  readonly property color subdued: Qt.alpha(foreground, 0.70)
  readonly property color accent: Commons.Color.accent
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property string phoneIcon: "󰄜"
  readonly property bool applying: worker.running && worker.action !== "status"

  implicitWidth: barButton.implicitWidth
  implicitHeight: barButton.implicitHeight

  function open() {
    if (opened || !bar)
      return
    selectedRow = 0
    actionError = ""
    opened = true
    run("status")
  }

  function close() {
    opened = false
    pendingAction = ""
  }

  function toggle() {
    if (opened) close()
    else open()
  }

  function run(action) {
    if (worker.running) {
      if (worker.action === "status" && action !== "status")
        pendingAction = action
      return
    }
    worker.action = action
    worker.running = true
  }

  function finish(action, output, code) {
    if (pendingAction) {
      const nextAction = pendingAction
      pendingAction = ""
      Qt.callLater(function() { if (root.opened) root.run(nextAction) })
    }
    var next
    try {
      next = JSON.parse(output)
      if (!next || typeof next.sharing !== "string" || typeof next.side !== "string")
        throw new Error("Invalid phone status")
      snapshot = next
    } catch (_) {
      snapshot = null
      actionError = strings.t("actionFailed")
      return
    }

    if (action !== "status" || next.error || code !== 0) {
      const knownErrors = ["side-unavailable", "sharing-unavailable", "notifications-unavailable",
        "clipboard-unavailable", "reconnect-failed", "unknown-command"]
      actionError = knownErrors.includes(next.error) ? strings.t("error." + next.error)
        : next.error || code !== 0 ? strings.t("actionFailed") : ""
    }
  }

  function chooseSide(side) {
    if (snapshot && snapshot.side !== "unknown" && snapshot.side !== side)
      run(side === "left" ? "side-left" : "side-right")
  }

  function moveRow(delta) {
    selectedRow = (selectedRow + delta + 5) % 5
  }

  function activateRow(row) {
    if (!snapshot || applying)
      return
    selectedRow = row
    switch (row) {
    case 0:
      chooseSide(snapshot.side === "left" ? "right" : "left")
      break
    case 1:
      if (snapshot.sharing !== "unavailable") run("toggle-sharing")
      break
    case 2:
      if (typeof snapshot.notifications === "boolean") run("toggle-notifications")
      break
    case 3:
      if (typeof snapshot.clipboard === "boolean") run("toggle-clipboard")
      break
    case 4:
      run("reconnect")
      break
    }
  }

  function toggleLabel(value) {
    return strings.t(typeof value === "boolean" ? (value ? "on" : "off") : "unknown")
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    id: worker
    property string action: "status"
    command: [Quickshell.env("HOME") + "/.local/bin/phone-edge", action]
    stdout: StdioCollector { id: result }
    onExited: function(code) { root.finish(action, result.text, code) }
  }

  Timer {
    interval: 3500
    running: root.opened
    repeat: true
    onTriggered: root.run("status")
  }

  WidgetButton {
    id: barButton
    anchors.fill: parent
    bar: root.bar
    text: root.phoneIcon
    tooltipText: strings.t("tooltip")
    onPressed: function(button) {
      if (button === Qt.LeftButton)
        root.toggle()
    }
  }

  component PanelText: Text {
    textFormat: Text.PlainText
    color: root.foreground
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
  }

  component ActionRow: Rectangle {
    id: row
    required property int rowIndex
    required property string label
    required property string glyph
    property string shortcut: ""
    property string valueText: ""
    property bool valueOn: false
    property bool available: true
    property bool clickable: true
    default property alias extra: extraSlot.data

    width: parent.width
    height: Style.space(42)
    radius: Style.space(7)
    color: root.selectedRow === rowIndex
      ? Qt.alpha(root.accent, 0.14)
      : rowMouse.containsMouse ? Qt.alpha(root.foreground, 0.07) : "transparent"
    border.width: root.selectedRow === rowIndex ? 1 : 0
    border.color: Qt.alpha(root.accent, 0.45)

    MouseArea {
      id: rowMouse
      anchors.fill: parent
      enabled: row.clickable && row.available && !root.applying
      hoverEnabled: enabled
      cursorShape: Qt.PointingHandCursor
      onClicked: root.activateRow(row.rowIndex)
    }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: Style.space(10)
      anchors.rightMargin: Style.space(10)
      spacing: Style.space(9)

      PanelText {
        text: row.glyph
        color: row.rowIndex === root.selectedRow ? root.accent : root.subdued
        font.pixelSize: Style.font.subtitle
        Layout.preferredWidth: Style.space(21)
      }

      PanelText {
        text: row.label
        Layout.fillWidth: true
        elide: Text.ElideRight
      }

      PanelText {
        visible: row.valueText !== ""
        text: row.valueText
        color: row.valueOn ? root.accent : root.subdued
        font.pixelSize: Style.font.caption
        font.bold: row.valueOn
      }

      PanelText {
        visible: row.shortcut !== ""
        text: row.shortcut
        color: root.subdued
        font.pixelSize: Style.font.caption
        horizontalAlignment: Text.AlignHCenter
        Layout.preferredWidth: Style.space(18)
      }

      RowLayout {
        id: extraSlot
        visible: children.length > 0
        spacing: Style.space(4)
        LayoutMirroring.enabled: false
        LayoutMirroring.childrenInherit: true
      }
    }
  }

  component SideButton: Rectangle {
    id: choice
    required property string side
    required property string label
    readonly property bool selected: root.snapshot !== null && root.snapshot.side === side
    Layout.preferredHeight: Style.space(28)
    Layout.preferredWidth: Math.max(Style.space(58), sideText.implicitWidth + Style.space(14))
    radius: Style.space(5)
    color: selected ? Qt.alpha(root.accent, 0.23)
      : sideMouse.containsMouse ? Qt.alpha(root.foreground, 0.12) : Qt.alpha(root.foreground, 0.065)

    PanelText {
      id: sideText
      anchors.centerIn: parent
      text: choice.label
      color: choice.selected ? root.accent : root.subdued
      font.pixelSize: Style.font.caption
      font.bold: choice.selected
    }

    MouseArea {
      id: sideMouse
      anchors.fill: parent
      enabled: root.snapshot !== null && root.snapshot.side !== "unknown" && !root.applying
      hoverEnabled: enabled
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        root.selectedRow = 0
        root.chooseSide(choice.side)
      }
    }
  }

  KeyboardPanel {
    id: panel
    owner: root
    bar: root.bar
    anchorItem: barButton
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(394))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      anchors.fill: parent
      implicitHeight: contentColumn.implicitHeight
      onMoveRequested: function(dx, dy) {
        if (dy !== 0) root.moveRow(dy)
        else if (dx !== 0 && root.selectedRow === 0) {
          var physicalDirection = LayoutMirroring.enabled ? -dx : dx
          root.chooseSide(physicalDirection < 0 ? "left" : "right")
        }
      }
      onTabRequested: function(direction) { root.moveRow(direction) }
      onActivateRequested: root.activateRow(root.selectedRow)
      onCloseRequested: root.close()
      onTextKey: function(key, modifiers) {
        if (modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
          return
        const row = ["b", "n", "c", "r"].indexOf(key.toLowerCase())
        if (row >= 0)
          root.activateRow(row + 1)
      }

      Column {
        id: contentColumn
        width: parent.width
        spacing: Style.space(4)

        RowLayout {
          width: parent.width
          spacing: Style.space(12)

          PanelText {
            text: root.phoneIcon
            color: root.accent
            font.pixelSize: Style.font.display
          }

          Column {
            Layout.fillWidth: true
            spacing: Style.space(2)

            PanelText {
              text: strings.t("title")
              font.pixelSize: Style.font.title
              font.bold: true
            }

            PanelText {
              width: parent.width
              elide: Text.ElideRight
              text: root.snapshot
                ? strings.t(root.snapshot.reachable === true ? "online"
                  : root.snapshot.reachable === false ? "offline" : "kdeUnavailable")
                : strings.t(root.actionError ? "unknown" : "checking")
              color: root.subdued
              font.pixelSize: Style.font.caption
            }
          }
        }

        Item { width: 1; height: Style.space(5) }

        ActionRow {
          rowIndex: 0
          label: strings.t("position")
          glyph: "󰍹"
          clickable: false
          SideButton { side: "left"; label: strings.t("left") }
          SideButton { side: "right"; label: strings.t("right") }
        }

        ActionRow {
          rowIndex: 1
          label: strings.t("input")
          glyph: "󰌌"
          shortcut: "B"
          available: root.snapshot !== null && root.snapshot.sharing !== "unavailable"
          valueText: strings.t(root.snapshot ? (
            root.snapshot.sharing === "off" ? "off" :
            root.snapshot.sharing === "connected" ? "connected" :
            root.snapshot.sharing === "waiting" ? "waiting" : "unknown"
          ) : "unknown")
          valueOn: root.snapshot !== null && root.snapshot.sharing === "connected"
        }

        ActionRow {
          rowIndex: 2
          label: strings.t("notifications")
          glyph: "󰂚"
          shortcut: "N"
          available: root.snapshot !== null && typeof root.snapshot.notifications === "boolean"
          valueText: root.toggleLabel(root.snapshot && root.snapshot.notifications)
          valueOn: available && root.snapshot.notifications
        }

        ActionRow {
          rowIndex: 3
          label: strings.t("clipboard")
          glyph: "󰆒"
          shortcut: "C"
          available: root.snapshot !== null && typeof root.snapshot.clipboard === "boolean"
          valueText: root.toggleLabel(root.snapshot && root.snapshot.clipboard)
          valueOn: available && root.snapshot.clipboard
        }

        ActionRow {
          rowIndex: 4
          label: strings.t("reconnect")
          glyph: "󰑓"
          shortcut: "R"
          available: root.snapshot !== null
          valueText: root.applying && worker.action === "reconnect" ? strings.t("waiting") : ""
        }

        PanelText {
          visible: root.actionError !== ""
          width: parent.width
          text: root.actionError
          wrapMode: Text.Wrap
          font.pixelSize: Style.font.caption
        }

        PanelText {
          width: parent.width
          topPadding: Style.space(6)
          text: strings.t("keyboardGuide")
          color: root.subdued
          font.pixelSize: Style.font.caption
          wrapMode: Text.Wrap
        }
      }
    }
  }
}
