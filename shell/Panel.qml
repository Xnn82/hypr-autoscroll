import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

Panel {
  id: root
  moduleName: "io.github.xnn82.hypr-autoscroll"
  ipcTarget: "hypr-autoscroll-widget"

  readonly property string icon: "󰍽"
  readonly property string pluginDir: Quickshell.env("HOME")
    + "/.config/omarchy/plugins/" + moduleName
  readonly property string sensitivityScript: pluginDir + "/scripts/set-sensitivity.sh"
  readonly property string shortcutNoticeScript: pluginDir + "/scripts/shortcut-notice.sh"
  readonly property string tuningScript: pluginDir + "/scripts/get-tuning.sh"
  readonly property string setTuningScript: pluginDir + "/scripts/set-tuning.sh"
  readonly property string toggleScript: pluginDir + "/scripts/toggle.sh"

  readonly property var sections: ["toggle", "sensitivity", "acceleration", "startup", "icon"]
  readonly property var startupOptions: [
    { value: "always-on", label: "On", tooltip: "Middle-button autoscroll is enabled at login" },
    { value: "always-off", label: "Off", tooltip: "Middle-button autoscroll is disabled at login" },
    { value: "last", label: "Last", tooltip: "Start with the mode from your last session" }
  ]
  readonly property int sectionIndex: Math.max(0, sections.indexOf(focusSection))

  property bool pluginAvailable: false
  property bool pluginEnabled: false
  property bool middleModeEnabled: false
  property bool autoscrollActive: false
  property real sensitivity: 4
  property real pendingSensitivity: 4
  property bool sensitivityQueued: false
  property real wheelAccumulator: 0
  property string focusSection: "toggle"
  property bool cursorActive: false

  property real acceleration: 1.075
  property real accelerationMin: 0.5
  property real accelerationMax: 3
  property real pendingAcceleration: 1.075
  property bool accelerationQueued: false

  property string startupMode: "last"
  property string pendingStartup: "last"
  property bool startupQueued: false
  property int startupHoverIndex: -1

  property bool themeIcon: true
  property bool pendingThemeIcon: true
  property bool themeIconQueued: false

  readonly property string toggleHint: middleModeEnabled
    ? "Restore normal middle click"
    : "Enable middle-button autoscroll"

  function applyStatus(raw) {
    var status = Model.parseStatus(raw)
    if (!status) {
      pluginAvailable = false
      return
    }

    pluginAvailable = status.available
    pluginEnabled = status.enabled
    middleModeEnabled = status.middleModeEnabled
    autoscrollActive = status.active
    if (!sensitivitySlider.dragging && !sensitivityProc.running)
      sensitivity = status.sensitivity
  }

  function applyTuning(raw) {
    var tuning = Model.parseTuning(raw)
    if (!tuning) return

    accelerationMin = tuning.accelerationMin
    // The widget stops at 3x even though the engine accepts up to 8x.
    accelerationMax = Math.min(3, tuning.accelerationMax)

    if (!accelerationSlider.dragging && !accelerationProc.running) {
      acceleration = tuning.acceleration
      pendingAcceleration = tuning.acceleration
    }
    if (!startupProc.running)
      startupMode = tuning.startup
    if (!themeIconProc.running) {
      themeIcon = tuning.themeIcon
      pendingThemeIcon = tuning.themeIcon
    }
  }

  function refresh() {
    if (!statusProc.running) statusProc.running = true
  }

  function refreshTuning() {
    if (!tuningProc.running) tuningProc.running = true
  }

  function hoverSection(section) {
    cursorActive = true
    focusSection = section
    if (section !== "startup")
      startupHoverIndex = -1
  }

  function toggleMiddleMode() {
    if (!pluginAvailable || actionProc.running) return
    actionProc.command = ["bash", toggleScript, "toggle"]
    actionProc.running = true
  }

  function previewSensitivity(value) {
    sensitivity = Model.clampSensitivity(value)
  }

  function setSensitivity(value) {
    pendingSensitivity = Model.clampSensitivity(value)
    sensitivity = pendingSensitivity

    if (sensitivityProc.running) {
      sensitivityQueued = true
      return
    }

    sensitivityQueued = false
    sensitivityProc.command = ["bash", sensitivityScript, pendingSensitivity.toFixed(2)]
    sensitivityProc.running = true
  }

  function previewAcceleration(value) {
    acceleration = Model.clampAcceleration(value, accelerationMin, accelerationMax)
  }

  function setAcceleration(value) {
    pendingAcceleration = Model.clampAcceleration(value, accelerationMin, accelerationMax)
    acceleration = pendingAcceleration

    if (accelerationProc.running) {
      accelerationQueued = true
      return
    }

    accelerationQueued = false
    accelerationProc.command = ["bash", setTuningScript, "acceleration", pendingAcceleration.toFixed(2)]
    accelerationProc.running = true
  }

  function setStartup(value) {
    pendingStartup = Model.clampStartup(value)
    startupMode = pendingStartup
    startupHoverIndex = -1

    if (startupProc.running) {
      startupQueued = true
      return
    }

    startupQueued = false
    startupProc.command = ["bash", setTuningScript, "startup", pendingStartup]
    startupProc.running = true
  }

  function setThemeIcon(value) {
    pendingThemeIcon = value === true
    themeIcon = pendingThemeIcon

    if (themeIconProc.running) {
      themeIconQueued = true
      return
    }

    themeIconQueued = false
    themeIconProc.command = ["bash", setTuningScript, "theme_icon", pendingThemeIcon ? "true" : "false"]
    themeIconProc.running = true
  }

  function moveCursor(direction) {
    cursorActive = true
    var next = Math.max(0, Math.min(sections.length - 1, sectionIndex + direction))
    focusSection = sections[next]
    if (focusSection !== "startup")
      startupHoverIndex = -1
  }

  function adjustCurrent(direction) {
    if (focusSection === "sensitivity") {
      setSensitivity(sensitivity + direction * 0.25)
    } else if (focusSection === "icon") {
      setThemeIcon(!themeIcon)
    } else if (focusSection === "acceleration") {
      setAcceleration(acceleration + direction * 0.1)
    } else if (focusSection === "startup") {
      const order = ["always-on", "always-off", "last"]
      let index = order.indexOf(startupMode)
      if (index < 0) index = order.length - 1
      index = (index + direction + order.length) % order.length
      setStartup(order[index])
    }
  }

  function activateCursor() {
    if (focusSection === "toggle") toggleMiddleMode()
    else if (focusSection === "startup" || focusSection === "icon") adjustCurrent(1)
  }

  // The bar can sit on any edge. BarIconButton already draws a square icon on
  // a vertical bar; sizing the slot from the orientation as well keeps the
  // widget aligned with the other icons there. KeyboardPanel opens the popup
  // away from whichever edge the bar is on.
  readonly property bool vertical: bar ? bar.vertical === true : false
  readonly property int barSize: bar ? bar.barSize : Style.bar.sizeHorizontal
  // The panel content is built even while the widget is previewed without a
  // bar (as `omarchy agent look plugin` does), so fall back to the theme
  // instead of reading through a null bar.
  readonly property string barFontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color barBackground: bar ? bar.background : Commons.Color.bar.background

  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? root.barSize : button.implicitHeight

  Component.onCompleted: {
    refresh()
    refreshTuning()
    shortcutNoticeProc.running = true
  }

  onOpenedChanged: {
    if (opened) {
      focusSection = "toggle"
      cursorActive = false
      startupHoverIndex = -1
      refresh()
      refreshTuning()
    }
  }

  Timer {
    interval: 1000
    running: true
    repeat: true
    onTriggered: root.refresh()
  }

  // Tells people still on the old SUPER + A toggle about the new default, once.
  Process {
    id: shortcutNoticeProc
    command: ["timeout", "5s", "bash", root.shortcutNoticeScript]
  }

  Process {
    id: statusProc
    command: ["timeout", "2s", "hyprctl", "-j", "hypr-autoscroll"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatus(text.length > 65536 ? text.slice(0, 65536) : text)
    }
  }

  Process {
    id: tuningProc
    command: ["timeout", "2s", "bash", root.tuningScript]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyTuning(text.length > 65536 ? text.slice(0, 65536) : text)
    }
  }

  Process {
    id: actionProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatus(text)
    }
    onRunningChanged: if (!running) root.refresh()
  }

  Process {
    id: sensitivityProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatus(text)
    }
    onRunningChanged: {
      if (running) return
      if (root.sensitivityQueued) root.setSensitivity(root.pendingSensitivity)
      else root.refresh()
    }
  }

  Process {
    id: accelerationProc
    stdout: StdioCollector { waitForEnd: true }
    onRunningChanged: {
      if (running) return
      if (root.accelerationQueued) root.setAcceleration(root.pendingAcceleration)
      else root.refreshTuning()
    }
  }

  Process {
    id: startupProc
    stdout: StdioCollector { waitForEnd: true }
    onRunningChanged: {
      if (running) return
      if (root.startupQueued) root.setStartup(root.pendingStartup)
      else root.refreshTuning()
    }
  }

  Process {
    id: themeIconProc
    stdout: StdioCollector { waitForEnd: true }
    onRunningChanged: {
      if (running) return
      if (root.themeIconQueued) root.setThemeIcon(root.pendingThemeIcon)
      else root.refreshTuning()
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.icon
    active: root.middleModeEnabled
    // Theme-colored is the default: use the bar foreground instead of the red
    // "urgent" accent when active, so the icon matches the other bar icons.
    // The BAR ICON toggle lets people who prefer the accent turn this off.
    useActiveColor: !root.themeIcon
    dimmed: !root.pluginAvailable || !root.pluginEnabled || !root.middleModeEnabled
    tooltipText: root.pluginAvailable
      ? (root.middleModeEnabled ? "Autoscroll on" : "Autoscroll off")
      : "Autoscroll plugin unavailable"
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton || mouseButton === Qt.MiddleButton)
        root.toggleMiddleMode()
      else
        root.toggle()
    }
    onWheelMoved: function(delta) {
      if (!root.pluginAvailable) return
      var wheel = Util.wheelSteps(root.wheelAccumulator, delta)
      root.wheelAccumulator = wheel.remainder
      if (wheel.steps !== 0)
        root.setSensitivity(root.sensitivity + wheel.steps * 0.25)
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(310))
    contentHeight: panel.fittedContentHeight(contentColumn.implicitHeight, Style.space(760))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) {
          root.cursorActive = true
          return
        }
        if (dy !== 0) root.moveCursor(dy)
        else if (dx !== 0) root.adjustCurrent(dx)
      }
      onActivateRequested: if (root.cursorActive) root.activateCursor()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: contentColumn
        width: parent.width
        spacing: Style.space(14)

        Item {
          id: hero
          width: parent.width
          implicitHeight: Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight, modeSwitch.implicitHeight)

          Text {
            id: heroIcon
            textFormat: Text.PlainText
            text: root.icon
            color: root.barForeground
            font.family: root.barFontFamily
            font.pixelSize: Style.font.display
            opacity: root.middleModeEnabled ? 1 : 0.5
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
          }

          Column {
            id: heroLabels
            anchors.left: heroIcon.right
            anchors.leftMargin: Style.space(14)
            anchors.right: modeSwitch.left
            anchors.rightMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              width: parent.width
              text: "Autoscroll"
              color: root.barForeground
              font.family: root.barFontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: !root.pluginAvailable
                ? "PLUGIN UNAVAILABLE"
                : (root.middleModeEnabled ? "MIDDLE BUTTON READY" : "NORMAL MIDDLE CLICK")
              color: Qt.darker(root.barForeground, 1.4)
              font.family: root.barFontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.2
              elide: Text.ElideRight
            }
          }

          ToggleSwitch {
            id: modeSwitch
            checked: root.middleModeEnabled
            busy: actionProc.running
            enabled: root.pluginAvailable && root.pluginEnabled
            hasCursor: root.cursorActive && root.focusSection === "toggle"
            foreground: root.barForeground
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            onHovered: function(hovered) {
              if (!hovered) return
              root.hoverSection("toggle")
            }
            onToggled: root.toggleMiddleMode()

            PanelToolTip {
              visible: modeSwitch.containsMouse
              text: root.toggleHint
              fontFamily: root.barFontFamily
            }
          }
        }

        PanelSeparator {
          foreground: root.barForeground
        }

        Column {
          width: parent.width
          spacing: Style.space(6)

          Item {
            width: parent.width
            implicitHeight: Math.max(sensitivityHeader.implicitHeight, sensitivityValue.implicitHeight)

            PanelSectionHeader {
              id: sensitivityHeader
              text: "SENSITIVITY"
              foreground: root.barForeground
              fontFamily: root.barFontFamily
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              id: sensitivityValue
              textFormat: Text.PlainText
              text: (sensitivitySlider.dragging ? sensitivitySlider.liveValue : root.sensitivity).toFixed(2) + "×"
              color: Qt.darker(root.barForeground, 1.4)
              font.family: root.barFontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              anchors.right: parent.right
              anchors.rightMargin: Style.space(6)
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          CursorSurface {
            width: parent.width
            height: sensitivitySlider.implicitHeight + Style.spacing.controlGap
            hasCursor: root.cursorActive && root.focusSection === "sensitivity"
            foreground: root.barForeground
            outline: true

            PanelSlider {
              id: sensitivitySlider
              bar: root.bar
              anchors.fill: parent
              anchors.leftMargin: Style.space(6)
              anchors.rightMargin: Style.space(6)
              minimum: 0.5
              maximum: 6
              step: 0.25
              tickCount: 11
              value: root.sensitivity
              onMoved: function(value) { root.previewSensitivity(value) }
              onReleased: function(value) { root.setSensitivity(value) }
            }

            HoverHandler {
              onHoveredChanged: if (hovered) root.hoverSection("sensitivity")
            }
          }

          Text {
            width: parent.width
            text: Model.sensitivityName(root.sensitivity).toUpperCase()
            color: Qt.darker(root.barForeground, 1.4)
            font.family: root.barFontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
            font.letterSpacing: 1.2
            horizontalAlignment: Text.AlignHCenter
          }
        }

        Column {
          width: parent.width
          spacing: Style.space(6)

          Item {
            width: parent.width
            implicitHeight: Math.max(accelerationHeader.implicitHeight, accelerationValue.implicitHeight)

            PanelSectionHeader {
              id: accelerationHeader
              text: "ACCELERATION"
              foreground: root.barForeground
              fontFamily: root.barFontFamily
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              id: accelerationValue
              textFormat: Text.PlainText
              text: (accelerationSlider.dragging ? accelerationSlider.liveValue : root.acceleration).toFixed(2)
              color: Qt.darker(root.barForeground, 1.4)
              font.family: root.barFontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              anchors.right: parent.right
              anchors.rightMargin: Style.space(6)
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          CursorSurface {
            width: parent.width
            height: accelerationSlider.implicitHeight + Style.spacing.controlGap
            hasCursor: root.cursorActive && root.focusSection === "acceleration"
            foreground: root.barForeground
            outline: true

            PanelSlider {
              id: accelerationSlider
              bar: root.bar
              anchors.fill: parent
              anchors.leftMargin: Style.space(6)
              anchors.rightMargin: Style.space(6)
              minimum: root.accelerationMin
              maximum: root.accelerationMax
              step: 0.1
              tickCount: 8
              value: root.acceleration
              onMoved: function(value) { root.previewAcceleration(value) }
              onReleased: function(value) { root.setAcceleration(value) }
            }

            HoverHandler {
              onHoveredChanged: if (hovered) root.hoverSection("acceleration")
            }
          }

          Text {
            width: parent.width
            text: Model.accelerationName(root.acceleration).toUpperCase()
            color: Qt.darker(root.barForeground, 1.4)
            font.family: root.barFontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
            font.letterSpacing: 1.2
            horizontalAlignment: Text.AlignHCenter
          }
        }

        Column {
          width: parent.width
          spacing: Style.space(6)

          PanelSectionHeader {
            text: "STARTUP DEFAULT"
            foreground: root.barForeground
            fontFamily: root.barFontFamily
          }

          CursorSurface {
            width: parent.width
            height: startupGroup.implicitHeight + Style.spacing.controlGap
            hasCursor: root.cursorActive && root.focusSection === "startup"
            foreground: root.barForeground
            outline: true

            ButtonGroup {
              id: startupGroup
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: Style.space(6)
              anchors.rightMargin: Style.space(6)
              anchors.verticalCenter: parent.verticalCenter
              options: root.startupOptions
              value: root.startupMode
              cursorIndex: root.cursorActive && root.focusSection === "startup"
                ? (root.startupHoverIndex >= 0 ? root.startupHoverIndex : startupGroup.selectedOptionIndex())
                : -1
              focusable: false
              spacing: Style.space(8)
              foreground: root.barForeground
              background: root.barBackground
              fontSize: Style.font.caption
              onChanged: function(value) { root.setStartup(value) }
              onHovered: function(index, hovered) {
                root.startupHoverIndex = hovered ? index : -1
                if (hovered) root.hoverSection("startup")
              }
            }
          }

          Text {
            width: parent.width
            text: Model.startupName(root.startupMode).toUpperCase()
            color: Qt.darker(root.barForeground, 1.4)
            font.family: root.barFontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
            font.letterSpacing: 1.2
            horizontalAlignment: Text.AlignHCenter
          }
        }

        Column {
          width: parent.width
          spacing: Style.space(6)

          PanelSectionHeader {
            text: "BAR ICON"
            foreground: root.barForeground
            fontFamily: root.barFontFamily
          }

          Toggle {
            id: themeIconToggle
            width: parent.width
            label: "Theme-colored icon"
            description: "Use the bar foreground instead\nof the accent when active"
            checked: root.themeIcon
            foreground: root.barForeground
            fontFamily: root.barFontFamily
            hasCursor: root.cursorActive && root.focusSection === "icon"
            onHovered: function(hovered) {
              if (hovered) root.hoverSection("icon")
            }
            onClicked: {
              root.hoverSection("icon")
              root.setThemeIcon(!root.themeIcon)
            }
          }
        }
      }
    }
  }
}
