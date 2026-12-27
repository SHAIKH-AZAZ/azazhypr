import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland
import "../theme"

// Live thumbnails of the workspaces, one card each: the panel the workspaces
// bubble grows into on hover. Windows are captured while this is loaded.
// Clicking a card switches to that workspace.
Row {
    id: root

    readonly property var workspaces: Hyprland.workspaces.values.filter(workspace => workspace.id > 0).sort((a, b) => a.id - b.id)
    readonly property real cardWidth: 208
    spacing: 8

    // Window positions come from the last IPC snapshot; take a fresh one.
    Component.onCompleted: Hyprland.refreshToplevels()

    Repeater {
        model: root.workspaces

        Rectangle {
            id: card
            required property var modelData
            readonly property var monitor: modelData.monitor
            // Monitor size in logical pixels, which is what window positions use.
            readonly property real monW: monitor ? monitor.width / (monitor.scale || 1) : 1920
            readonly property real monH: monitor ? monitor.height / (monitor.scale || 1) : 1080
            readonly property real ratio: width / monW
            readonly property bool focused: Hyprland.focusedWorkspace === modelData

            width: root.cardWidth
            height: Math.round(width * monH / monW)
            radius: Theme.cardRadius
            color: Theme.surface
            clip: true

            // Outline drawn above the windows: a border on the card
            // itself sits under them and only its top edge shows.
            Rectangle {
                anchors.fill: parent
                z: 1
                radius: parent.radius
                color: "transparent"
                border.width: card.focused ? 2 : 1
                border.color: card.focused ? Theme.accent : (tap.hovered ? Theme.textSecondary : Theme.border)
            }

            Repeater {
                model: card.modelData.toplevels

                Item {
                    required property var modelData
                    readonly property var ipc: modelData.lastIpcObject
                    readonly property bool placed: !!(ipc && ipc.at && ipc.size)
                    visible: placed
                    x: placed ? (ipc.at[0] - (card.monitor ? card.monitor.x : 0)) * card.ratio : 0
                    y: placed ? (ipc.at[1] - (card.monitor ? card.monitor.y : 0)) * card.ratio : 0
                    width: placed ? ipc.size[0] * card.ratio : 0
                    height: placed ? ipc.size[1] * card.ratio : 0

                    Rectangle {
                        anchors.fill: parent
                        radius: 4
                        color: Theme.surfaceRaised
                    }
                    ScreencopyView {
                        anchors.fill: parent
                        captureSource: parent.modelData.wayland ? parent.modelData.wayland : null
                        live: true
                    }
                }
            }

            // Workspace number, bottom-left.
            Rectangle {
                z: 2
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 6
                width: 20; height: 20; radius: 10
                color: card.focused ? Theme.accent : Qt.rgba(0, 0, 0, 0.6)
                Text {
                    anchors.centerIn: parent
                    text: card.modelData.id
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontCaption
                    font.weight: Font.DemiBold
                }
            }

            HoverHandler { id: tap }
            TapHandler { onTapped: card.modelData.activate() }
        }
    }
}
