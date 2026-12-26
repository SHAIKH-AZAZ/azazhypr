import QtQuick
import QtQuick.Effects
import "../theme"

// A small black bubble that sits beside the island, iPhone "split island"
// style: an icon, optionally followed by a short label (a count). It pops out
// of the island's edge when `shown` turns on and is sucked back in when off.
Item {
    id: root

    property bool shown: false
    property string icon: ""
    property color tint: Theme.text
    property string label: ""
    // Children replace the icon and label, e.g. the workspace dots.
    property Component extra: null
    readonly property bool custom: extra !== null
    signal clicked()

    readonly property real size: Theme.compactHeight
    width: label === "" && !custom ? size : row.width + 24
    height: size
    Behavior on width { NumberAnimation { duration: 360; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springCurve } }

    // 0 = tucked into the island, 1 = out.
    property real reveal: shown ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: root.shown ? 520 : 300; easing.type: Easing.BezierSpline; easing.bezierCurve: root.shown ? Theme.springCurve : Theme.exitCurve } }
    visible: reveal > 0.01
    opacity: Math.min(1, reveal * 1.5)
    scale: 0.4 + 0.6 * reveal

    RectangularShadow {
        anchors.fill: bubble
        radius: bubble.radius
        blur: 14
        offset.y: 3
        color: Qt.rgba(0, 0, 0, 0.35)
    }

    Rectangle {
        id: bubble
        anchors.fill: parent
        radius: height / 2
        color: Theme.island
        border.color: Theme.border
        scale: tap.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springCurve } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 5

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

        TapHandler {
            id: tap
            onTapped: root.clicked()
        }
    }
}
