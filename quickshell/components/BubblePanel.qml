import QtQuick
import QtQuick.Effects
import "../theme"

// A panel that grows out from under a side bubble while the bubble is
// hovered, showing one of the island's tabs (tabs/<file>). The pointer can
// travel from the bubble into the panel without it closing.
Item {
    id: root

    property string file: ""            // e.g. "NotificationsTab.qml"
    property bool anchorHovered: false  // the bubble's hover state
    property bool allowed: true         // false closes it (island opened, fullscreen, ...)
    readonly property bool open: opened && allowed
    readonly property real padding: Theme.padding

    width: Theme.expandedWidth
    height: Theme.expandedHeight - 32 - 14   // what the tab gets inside the island
    transformOrigin: Item.Top

    property bool opened: false
    readonly property bool hovered: anchorHovered || hover.hovered
    onHoveredChanged: {
        if (hovered) { closeTimer.stop(); openTimer.restart(); }
        else { openTimer.stop(); closeTimer.restart(); }
    }
    onAllowedChanged: if (!allowed) opened = false
    Timer { id: openTimer; interval: 250; onTriggered: root.opened = true }
    Timer { id: closeTimer; interval: Theme.hoverCloseDelay; onTriggered: root.opened = false }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: root.open ? 460 : 220; easing.type: Easing.BezierSpline; easing.bezierCurve: root.open ? Theme.springCurve : Theme.exitCurve } }
    visible: reveal > 0.01
    opacity: Math.min(1, reveal * 1.5)
    scale: 0.85 + 0.15 * reveal

    HoverHandler { id: hover }

    RectangularShadow {
        anchors.fill: panel
        radius: panel.radius
        blur: 24
        offset.y: 8
        color: Qt.rgba(0, 0, 0, 0.5)
    }

    Rectangle {
        id: panel
        anchors.fill: parent
        radius: Theme.expandedRadius
        color: Theme.island
        border.color: Theme.border

        Loader {
            anchors.fill: parent
            anchors.margins: root.padding
            active: root.visible
            source: root.file !== "" ? "tabs/" + root.file : ""
        }
    }
}
