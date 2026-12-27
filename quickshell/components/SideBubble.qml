import QtQuick
import QtQuick.Effects
import "../theme"

// A small black bubble that sits beside the island, iPhone "split island"
// style: an icon, optionally followed by a short label (a count). It pops out
// of the island's edge when `shown` turns on and is sucked back in when off.
//
// With a `panel`, hovering the bubble grows the bubble itself into that panel,
// the way the island grows into its expanded view; leaving shrinks it back.
// The bubble's own width grows, so neighbours anchored to it slide aside.
Item {
    id: root

    property bool shown: false
    property string icon: ""
    property color tint: Theme.text
    property string label: ""
    // Replaces the icon and label, e.g. the workspace dots.
    property Component extra: null
    readonly property bool custom: extra !== null
    signal clicked()

    // ---- hover panel ----
    property Component panel: null
    property real panelPadding: Theme.padding
    property real panelRadius: Theme.expandedRadius
    readonly property Item surface: bubble      // the visible shape, for input masks
    readonly property bool open: opened && shown && panel !== null
    property bool opened: false

    readonly property real size: Theme.compactHeight
    property real compactWidth: label === "" && !custom ? size : row.width + 24
    Behavior on compactWidth { NumberAnimation { duration: 360; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springCurve } }
    width: lerp(compactWidth, panelWidth, t)
    height: size

    // 0 = tucked into the island, 1 = out.
    property real reveal: shown ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: root.shown ? 520 : 300; easing.type: Easing.BezierSpline; easing.bezierCurve: root.shown ? Theme.springCurve : Theme.exitCurve } }
    visible: reveal > 0.01
    opacity: Math.min(1, reveal * 1.5)
    scale: 0.4 + 0.6 * reveal

    // 0 = bubble, 1 = panel. The open spring overshoots past 1.
    property real progress: 0
    NumberAnimation on progress {
        id: grow
        running: false
        to: 1
        duration: Theme.expandDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.springCurve
    }
    NumberAnimation on progress {
        id: shrink
        running: false
        to: 0
        duration: Theme.collapseDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.smoothCurve
    }
    onOpenChanged: {
        if (open) { shrink.stop(); grow.restart(); }
        else { grow.stop(); shrink.restart(); }
    }

    readonly property bool hovered: hover.hovered
    onHoveredChanged: {
        if (hovered) { closeTimer.stop(); openTimer.restart(); }
        else { openTimer.stop(); closeTimer.restart(); }
    }
    onShownChanged: if (!shown) opened = false
    Timer { id: openTimer; interval: Theme.hoverOpenDelay + 180; onTriggered: root.opened = true }
    Timer { id: closeTimer; interval: Theme.hoverCloseDelay; onTriggered: root.opened = false }

    function lerp(a, b, t) { return a + (b - a) * t; }
    readonly property real panelWidth: content.item ? content.item.implicitWidth + 2 * panelPadding : size
    readonly property real panelHeight: content.item ? content.item.implicitHeight + 2 * panelPadding : size
    // Width and x must not overshoot past the panel's edges; height may.
    readonly property real t: Math.min(progress, 1)

    RectangularShadow {
        anchors.fill: bubble
        radius: bubble.radius
        blur: root.lerp(14, 36, root.t)
        offset.y: root.lerp(3, 12, root.t)
        color: Qt.rgba(0, 0, 0, root.lerp(0.35, 0.55, root.t))
    }

    Rectangle {
        id: bubble
        width: root.width
        height: root.lerp(root.size, root.panelHeight, root.progress)
        radius: root.lerp(root.size / 2, root.panelRadius, root.t)
        color: Theme.island
        border.color: Theme.border
        clip: true
        scale: tap.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springCurve } }

        HoverHandler { id: hover }

        Row {
            id: row
            x: (root.compactWidth - width) / 2
            y: (root.size - height) / 2
            spacing: 5
            opacity: Math.max(0, 1 - root.progress * 2.5)
            visible: opacity > 0

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.custom && root.icon !== ""
                name: root.icon
                color: root.tint
                size: 15
            }
            // No icon for this kind: a dot in its colour.
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.custom && root.icon === ""
                width: 9; height: 9; radius: 4.5
                color: root.tint
            }
            Loader {
                anchors.verticalCenter: parent.verticalCenter
                active: root.custom
                sourceComponent: root.extra
            }
            // Same size and weight as the island's clock; tabular digits so
            // the bubble does not twitch as numbers change.
            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.label !== ""
                text: root.label
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        // Fixed-size panel content, revealed by the growing bubble rather
        // than squeezed by it. Loaded only while the panel is showing.
        Loader {
            id: content
            x: root.panelPadding
            y: root.panelPadding
            active: root.open || root.progress > 0
            sourceComponent: root.panel
            opacity: Math.max(0, Math.min(1, (root.progress - 0.35) / 0.5))
        }

        // Clicking the bubble opens its tab in the island; not while it is a panel.
        TapHandler {
            id: tap
            enabled: root.progress < 0.01
            onTapped: root.clicked()
        }
    }
}
