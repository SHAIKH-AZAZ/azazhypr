import QtQuick
import Quickshell
import Quickshell.Wayland
import "services"
import "theme"
import "components"

// Lockscreen in the island's style. WlSessionLock makes one surface per
// screen; state and PAM live in services/Lock.qml.
WlSessionLock {
    locked: Lock.locked

    WlSessionLockSurface {
        id: surface

        color: Theme.island

        SystemClock {
            id: clock
            precision: SystemClock.Seconds
        }

        Item {
            id: content
            anchors.fill: parent

            opacity: 0
            scale: 0.97
            Component.onCompleted: { opacity = 1; scale = 1; }
            states: State {
                when: Lock.unlocking
                PropertyChanges { target: content; opacity: 0; scale: 1.03 }
            }
            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

            // Soft accent glow behind the clock.
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.12
                width: parent.width * 0.6
                height: width * 0.5
                radius: height / 2
                color: Theme.accent
                opacity: 0.07
            }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.2
                spacing: 4

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
                    color: Theme.textSecondary
                    font.pixelSize: Theme.fontTitle + 4
                    font.weight: Font.Medium
                }

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    font.pixelSize: 128
                    font.weight: Font.DemiBold
                    font.letterSpacing: -4
                }
            }

            // Password pill.
            Rectangle {
                id: pill

                property real shake: 0

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: shake
                y: parent.height * 0.58
                width: 340
                height: 52
                radius: height / 2
                color: Theme.surface
                border.width: 1
                border.color: Lock.failed ? Theme.red : input.activeFocus ? Theme.accent : Theme.border
                Behavior on border.color { ColorAnimation { duration: 160 } }

                SequentialAnimation {
                    id: shakeAnim
                    loops: 1
                    NumberAnimation { target: pill; property: "shake"; to: -12; duration: 50 }
                    NumberAnimation { target: pill; property: "shake"; to: 10; duration: 70 }
                    NumberAnimation { target: pill; property: "shake"; to: -6; duration: 60 }
                    NumberAnimation { target: pill; property: "shake"; to: 0; duration: 60 }
                }

                Connections {
                    target: Lock
                    function onFailedAttempt() {
                        input.text = "";
                        shakeAnim.restart();
                    }
                }

                Icon {
                    id: lockIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    name: "lock"
                    size: 18
                    color: Lock.failed ? Theme.red : Theme.textSecondary
                }

                Spinner {
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Lock.checking || Lock.unlocking
                    running: visible
                }

                TextInput {
                    id: input
                    anchors.left: lockIcon.right
                    anchors.right: parent.right
                    anchors.leftMargin: 12
                    anchors.rightMargin: 44
                    anchors.verticalCenter: parent.verticalCenter
                    focus: true
                    echoMode: TextInput.Password
                    passwordCharacter: "●"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontTitle
                    font.letterSpacing: 2
                    selectionColor: Theme.accent
                    readOnly: Lock.checking || Lock.unlocking
                    clip: true

                    Component.onCompleted: forceActiveFocus()
                    onTextChanged: if (text !== "") Lock.failed = false
                    onAccepted: Lock.submit(text)
                    Keys.onEscapePressed: text = ""

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: Lock.checking ? "Checking…" : "Enter password"
                        color: Theme.textTertiary
                        font.pixelSize: Theme.fontBody
                    }
                }
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: pill.bottom
                anchors.topMargin: 12
                text: Lock.message
                color: Theme.red
                font.pixelSize: Theme.fontSmall
                opacity: Lock.failed ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }

            // Bottom cards: media, weather, battery.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 48
                spacing: 12

                Rectangle {
                    visible: Media.player !== null && Media.title !== ""
                    width: 320
                    height: 72
                    radius: Theme.cardRadius
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    RoundedImage {
                        id: art
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 48
                        height: 48
                        radius: 10
                        source: Media.art
                    }

                    Column {
                        anchors.left: art.right
                        anchors.right: playButton.left
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Label {
                            width: parent.width
                            text: Media.title
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        Label {
                            width: parent.width
                            text: Media.artist
                            color: Theme.textSecondary
                            font.pixelSize: Theme.fontSmall
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        id: playButton
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 36
                        height: 36
                        radius: 18
                        color: playArea.containsMouse ? Theme.surfaceRaised : "transparent"

                        Icon {
                            anchors.centerIn: parent
                            name: Media.playing ? "pause" : "play"
                            size: 18
                        }

                        MouseArea {
                            id: playArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: Media.toggle()
                        }
                    }
                }

                Rectangle {
                    visible: Weather.enabled && Weather.temperature !== ""
                    width: weatherRow.implicitWidth + 32
                    height: 72
                    radius: Theme.cardRadius
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    Row {
                        id: weatherRow
                        anchors.centerIn: parent
                        spacing: 10

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: Weather.icon
                            size: 24
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Label { text: Weather.temperature; font.weight: Font.DemiBold }
                            Label {
                                text: Weather.condition
                                color: Theme.textSecondary
                                font.pixelSize: Theme.fontSmall
                            }
                        }
                    }
                }

                Rectangle {
                    visible: Battery.available
                    width: batteryRow.implicitWidth + 32
                    height: 72
                    radius: Theme.cardRadius
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    Row {
                        id: batteryRow
                        anchors.centerIn: parent
                        spacing: 8

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: Battery.charging ? "bolt" : "battery"
                            size: 20
                            color: Battery.charging ? Theme.green : Battery.percent <= 20 ? Theme.red : Theme.text
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Battery.percent + "%"
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }
}
