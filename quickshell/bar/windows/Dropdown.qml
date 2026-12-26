import QtQuick
import Quickshell
import "../panels"   // static import so the panel dir is scanned (siblings resolve)
import "../services"

// One popup per bar; `name` picks the panel file in panels/, "" hides it.
// To add a panel: drop panels/FooPanel.qml (root item, optional `signal close()`),
// add it to `files`, call bar.toggle("foo", item) from a module.
//
// Morph (pattern from bnsplits/dotfiles BarModule.qml): the card starts as a pill the size of the
// module that opened it, grows into the panel with an outBack overshoot, and shrinks back into the
// pill on close. Switching panels shrinks the old one first, then grows the new one.
PopupWindow {
    id: root

    required property var bar
    property string name: ""   // what the bar wants open
    property real cx: 0        // center x of the module that opened it (bar coords)
    property real cw: 0        // width of that module

    readonly property var files: ({
        dashboard: "DashboardPanel",
        calendar: "CalendarPanel",
        media: "MediaPanel",
        audio: "AudioPanel",
        bluetooth: "BluetoothPanel",
        network: "NetworkPanel",
        brightness: "BrightnessPanel",
        battery: "BatteryPanel",
        notifications: "NotificationsPanel",
        system: "SystemPanel",
        activity: "ActivityPanel",
        weather: "WeatherPanel"
    })
    readonly property var widths: ({ calendar: 420, bluetooth: 360, dashboard: 410, notifications: 390, activity: 440, weather: 460, battery: 380, network: 360 })

    // ---- morph state ----
    // `shown` lags `name`: it keeps the old panel rendered while it shrinks.
    // Geometry is frozen in settle(), because toggle() moves cx before the old panel has collapsed.
    property string shown: ""
    property real open: 0      // 0 = pill, 1 = full panel (overshoots past 1 on grow)
    property real popX: 4      // popup x in bar coords
    property real pillX: 0     // pill center, popup coords
    property real pillW: 32
    readonly property int pillH: 30
    readonly property int pad: 16   // transparent room below the card for the outBack overshoot

    readonly property int w: widths[shown] ?? 320
    // never taller than the space below the bar: a popup that does not fit gets shifted/clipped by the
    // compositor (buttons then miss their clicks). Longer content scrolls instead.
    readonly property real maxH: Math.max(240, (bar.screen?.height ?? 1080) - bar.height - 24)
    readonly property real fullH: Math.min(body.implicitHeight + 24, maxH)

    function lerp(a, b, t) { return a + (b - a) * t }

    function settle() {
        shown = name;
        if (name === "") return;
        popX = Math.max(4, Math.min(bar.width - w - 4, cx - w / 2));
        pillX = cx - popX;
        pillW = Math.max(32, cw);
        open = 0;
        grow.restart();
    }

    onNameChanged: {
        if (shown === "") settle();
        else { grow.stop(); shrink.restart(); }   // shrink from wherever it is, settle() picks up the new name
    }

    NumberAnimation {
        id: grow
        target: root; property: "open"; to: 1
        duration: 420
        easing.type: Easing.OutBack; easing.overshoot: 1.2
    }
    NumberAnimation {
        id: shrink
        target: root; property: "open"; to: 0
        duration: 200
        easing.type: Easing.InCubic
        onFinished: root.settle()
    }

    anchor.window: bar
    anchor.rect: Qt.rect(popX, bar.height + 4, 1, 1)
    implicitWidth: w
    implicitHeight: fullH + pad
    visible: shown !== ""
    color: "transparent"
    mask: Region { item: card }   // the overshoot padding and the area around the pill stay click-through

    function close() { bar.drop = "" }

    Rectangle {
        id: card

        readonly property real t: Math.min(root.open, 1)   // x/width must not overshoot past the window edge
        x: root.lerp(root.pillX - root.pillW / 2, 0, t)
        width: root.lerp(root.pillW, root.w, t)
        height: root.lerp(root.pillH, root.fullH, root.open)
        radius: root.lerp(root.pillH / 2, 12, t)
        color: Theme.bg
        border { width: 1; color: Theme.subtle }
        clip: true

        // Content stays at its final size and position; the card only reveals it, so panels do not
        // reflow on every animation frame.
        Item {
            x: -card.x
            width: root.w
            height: root.fullH
            opacity: Math.max(0, Math.min(1, root.open * 2 - 1))

            // scrolls (wheel / drag) when the panel is taller than the popup
            Flickable {
                id: flick
                x: 12; y: 12
                width: parent.width - 24
                height: parent.height - 24
                contentWidth: width
                contentHeight: body.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Loader {
                    id: body
                    width: flick.width
                    source: root.files[root.shown] ? Qt.resolvedUrl("../panels/" + root.files[root.shown] + ".qml") : ""
                    onLoaded: flick.contentY = 0
                }
            }
            // thin scroll indicator
            Rectangle {
                visible: flick.contentHeight > flick.height + 1
                x: parent.width - 7; width: 3; radius: 1.5
                y: 12 + flick.height * (flick.contentY / flick.contentHeight)
                height: Math.max(24, flick.height * flick.height / flick.contentHeight)
                color: Qt.alpha(Theme.fg, 0.35)
            }
        }

        Connections {
            target: body.item
            ignoreUnknownSignals: true
            function onClose() { root.close() }
        }
    }
}
