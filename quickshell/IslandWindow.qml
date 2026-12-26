import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "services"
import "components"
import "theme"

// One island per monitor, anchored top-centre. The window spans the full width
// so the pill can grow, while the input mask limits the pointer to the pill.
PanelWindow {
    id: window

    required property var modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }
    // Room for the expanded pill plus its shadow.
    implicitHeight: Theme.topMargin + Theme.expandedHeight + 48
    // Keep windows below the compact pill so it never covers tab bars or
    // title bars; the expanded island still opens over them. The extra 4px
    // roughly matches the gap above the pill. While the island is hidden the
    // space goes back to the windows.
    exclusiveZone: fullscreen ? 0 : Theme.topMargin + Theme.compactHeight + 4
    // The keyboard while expanded (Escape closes it, a view may read keys)
    // or while a view needs it; Hyprland won't hand an "on demand" overlay the
    // keyboard, so it is taken exclusively for that time and given back.
    WlrLayershell.keyboardFocus: window.expanded || IslandState.wantsKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    WlrLayershell.namespace: "latto-island"
    WlrLayershell.layer: WlrLayer.Overlay
    // While hidden the island takes no input, so clicks reach the fullscreen app.
    mask: Region {
        item: window.mode === "hidden" ? null : pill
        Region { item: splitBubble.visible ? splitBubble : null }
        Region { item: statusBubble.visible ? statusBubble : null }
        Region { item: workspacesBubble.visible ? workspacesBubble : null }
        Region { item: statsBubble.visible ? statsBubble : null }
        Region { item: workspacePreview.visible ? workspacePreview : null }
        Region { item: notificationsPanel.visible ? notificationsPanel : null }
        Region { item: statsPanel.visible ? statsPanel : null }
    }

    // `open` follows the pointer with a short delay each way: brushing past
    // does not open the island, and leaving it always closes it.
    property bool open: false

    // A fullscreen window on this monitor (not a maximized one) hides the
    // island, as does IslandState.hidden; only notifications bring it back,
    // growing out of a dot and shrinking back into one.
    readonly property var hyprMonitor: Hyprland.monitorFor(modelData)
    readonly property bool fullscreen: IslandState.hidden || Settings.hideInFullscreen === true
        && !!(hyprMonitor && hyprMonitor.activeWorkspace && hyprMonitor.activeWorkspace.hasFullscreen)
        && hyprMonitor.activeWorkspace.toplevels.values.some(t => t.lastIpcObject && t.lastIpcObject.fullscreen === 2)

    // Toplevels' fullscreen state comes from their last IPC snapshot.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "fullscreen")
                Hyprland.refreshToplevels();
        }
    }

    readonly property bool expanded: open
    readonly property string mode: {
        if (expanded)
            return "expanded";
        // In fullscreen only notifications come through.
        if (fullscreen)
            return Activities.find("notification") ? "notification" : "hidden";
        if (Activities.current)
            return modeFor(Activities.current.kind);
        return Settings.mediaAlwaysShown === true && Media.playing ? "media" : "idle";
    }

    // The notification banner takes the pointer: hovering it pauses it
    // instead of opening the island, so it can be clicked.
    readonly property bool bannerMode: mode === "notification"

    function modeFor(kind) {
        if (kind === "notification") return "notification";
        if (kind === "nowPlaying") return "media";
        if (kind === "claude") return "claude";
        return "alert";
    }



    Timer {
        id: openTimer
        interval: Theme.hoverOpenDelay
        onTriggered: window.open = true
    }

    // When a view lets go, close if the pointer has already left. Opening on
    // request (keybind, script) stays open until the pointer passes over the
    // island and leaves, or a close request arrives.
    Connections {
        target: IslandState
        function onHeldOpenChanged() {
            if (!IslandState.heldOpen && !hover.hovered)
                closeTimer.restart();
        }
        function onOpenRequested(tab) {
            if (tab !== "")
                expandedView.selectTab(tab);
            openTimer.stop();
            closeTimer.stop();
            window.open = true;
        }
        function onCloseRequested() {
            openTimer.stop();
            closeTimer.stop();
            window.open = false;
        }
    }

    Timer {
        id: closeTimer
        interval: Theme.hoverCloseDelay
        // A view typing into a field keeps the island open; see IslandState.
        onTriggered: if (!IslandState.heldOpen) window.open = false
    }

    RectangularShadow {
        anchors.fill: pill
        radius: pill.radius
        blur: window.expanded ? 36 : 14
        offset.y: window.expanded ? 12 : 3
        color: Qt.rgba(0, 0, 0, window.expanded ? 0.55 : 0.35)
        opacity: pill.opacity
        scale: pill.scale
        transformOrigin: Item.Top

        Behavior on blur { NumberAnimation { duration: Theme.expandDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.smoothCurve } }
    }

    Rectangle {
        id: pill

        anchors.top: parent.top
        anchors.topMargin: Theme.topMargin
        anchors.horizontalCenter: parent.horizontalCenter
        transformOrigin: Item.Top

        width: Theme.idleWidth
        height: Theme.compactHeight
        radius: Theme.compactHeight / 2
        color: Theme.island
        border.color: Theme.border
        border.width: 1
        clip: true

        // 1 while shown; 0 shrinks the dot to nothing as the island hides.
        property real reveal: 1
        // A quick squeeze when the collapsed pill is pressed.
        property real pressScale: tap.pressed && !window.expanded ? 0.95 : 1
        Behavior on pressScale {
            NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springCurve }
        }

        opacity: reveal
        scale: pressScale * (0.3 + 0.7 * reveal)

        state: window.mode
        states: [
            State {
                name: "hidden"
                PropertyChanges {
                    target: pill
                    width: Theme.dotSize
                    height: Theme.dotSize
                    radius: Theme.dotSize / 2
                    reveal: 0
                }
                PropertyChanges { target: compact; opacity: 0; scale: 0.92; blur: Theme.hiddenBlur }
            },
            State {
                name: "idle"
                PropertyChanges { target: pill; width: compact.idleWidth }
            },
            State {
                name: "media"
                PropertyChanges { target: pill; width: Theme.activityWidth }
            },
            State {
                name: "alert"
                PropertyChanges { target: pill; width: Theme.activityWidth }
            },
            State {
                name: "claude"
                PropertyChanges { target: pill; width: Theme.activityWidth }
            },

            State {
                name: "notification"
                PropertyChanges {
                    target: pill
                    width: Theme.notificationWidth
                    height: Theme.notificationHeight
                    radius: Theme.notificationRadius
                }
                PropertyChanges { target: compact; opacity: 0; scale: 0.92; blur: Theme.hiddenBlur }
                PropertyChanges { target: popup; opacity: 1; scale: 1; blur: 0 }
            },
            State {
                name: "expanded"
                PropertyChanges {
                    target: pill
                    width: Theme.expandedWidth
                    height: Theme.expandedHeight
                    radius: Theme.expandedRadius
                }
                PropertyChanges { target: compact; opacity: 0; scale: 1.08; blur: Theme.hiddenBlur }
                PropertyChanges { target: expandedView; opacity: 1; scale: 1; blur: 0 }
            }
        ]

        transitions: [
            // Into hiding: the content leaves, the island flattens and draws in
            // to a dot, and the dot fades away.
            Transition {
                to: "hidden"
                SequentialAnimation {
                    ParallelAnimation {
                        NumberAnimation {
                            targets: [compact, popup, expandedView]
                            properties: "opacity,scale,blur"
                            duration: 160
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.exitCurve
                        }
                        NumberAnimation {
                            target: pill
                            properties: "height,radius"
                            duration: 300
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.smoothCurve
                        }
                    }
                    NumberAnimation {
                        target: pill
                        property: "width"
                        duration: 360
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.smoothCurve
                    }
                    NumberAnimation {
                        target: pill
                        property: "reveal"
                        duration: 240
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.exitCurve
                    }
                }
            },
            // Out of hiding: a dot pops in, stretches into a pill, then grows
            // to full size while its content sharpens in.
            Transition {
                from: "hidden"
                SequentialAnimation {
                    NumberAnimation {
                        target: pill
                        property: "reveal"
                        duration: 300
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.springCurve
                    }
                    PauseAnimation { duration: 70 }
                    NumberAnimation {
                        target: pill
                        property: "width"
                        duration: 440
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.springCurve
                    }
                    ParallelAnimation {
                        NumberAnimation {
                            target: pill
                            properties: "height,radius"
                            duration: 440
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.springCurve
                        }
                        SequentialAnimation {
                            PauseAnimation { duration: 120 }
                            NumberAnimation {
                                targets: [compact, popup, expandedView]
                                properties: "opacity,scale,blur"
                                duration: 340
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Theme.smoothCurve
                            }
                        }
                    }
                }
            },
            // Open: the pill springs out, the compact row fades away first and
            // the expanded content blooms in once the pill has some room.
            Transition {
                from: "idle,media,alert,notification,claude"
                to: "expanded"
                ParallelAnimation {
                    NumberAnimation {
                        target: pill
                        properties: "width,height,radius"
                        duration: Theme.expandDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.springCurve
                    }
                    NumberAnimation {
                        targets: [compact, popup]
                        properties: "opacity,scale,blur"
                        duration: 160
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.exitCurve
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: 110 }
                        NumberAnimation {
                            target: expandedView
                            properties: "opacity,scale,blur"
                            duration: 400
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.smoothCurve
                        }
                    }
                }
            },
            // Close: content leaves quickly, then the pill settles back.
            Transition {
                from: "expanded"
                to: "idle,media,alert,notification,claude"
                ParallelAnimation {
                    NumberAnimation {
                        target: pill
                        properties: "width,height,radius"
                        duration: Theme.collapseDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.settleCurve
                    }
                    NumberAnimation {
                        target: expandedView
                        properties: "opacity,scale,blur"
                        duration: 140
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.exitCurve
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: 170 }
                        NumberAnimation {
                            targets: [compact, popup]
                            properties: "opacity,scale,blur"
                            duration: 280
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.smoothCurve
                        }
                    }
                }
            },
            // Between collapsed modes (idle, media, alert, notification): a
            // springy morph while the compact row and the banner cross-fade.
            Transition {
                ParallelAnimation {
                    NumberAnimation {
                        target: pill
                        properties: "width,height,radius"
                        duration: Theme.morphDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.springCurve
                    }
                    NumberAnimation {
                        targets: [compact, popup]
                        properties: "opacity,scale,blur"
                        duration: 300
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.smoothCurve
                    }
                }
            }
        ]

        HoverHandler {
            id: hover
            onHoveredChanged: {
                // Over a notification banner the pointer pauses it instead of
                // opening the island, so the banner can be clicked.
                if (window.bannerMode) {
                    Activities.hold("notification", hovered);
                    if (hovered)
                        return;
                }
                if (hovered) {
                    closeTimer.stop();
                    if (Settings.hoverToExpand)
                        openTimer.restart();
                } else {
                    openTimer.stop();
                    closeTimer.restart();
                }
            }
        }

        Shortcut {
            sequence: "Escape"
            enabled: window.expanded
            onActivated: {
                openTimer.stop();
                closeTimer.stop();
                window.open = false;
            }
        }

        // Clicking opens the island (needed when hoverToExpand is off). It does
        // not pin it: leaving with the pointer still closes it.
        TapHandler {
            id: tap
            onTapped: {
                openTimer.stop();
                window.open = true;
            }
        }

        CompactView {
            id: compact
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Theme.compactHeight
            transformOrigin: Item.Top
            mode: window.mode
            visible: opacity > 0
            enabled: !window.expanded
        }


        NotificationPopup {
            id: popup
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.notificationWidth
            height: Theme.notificationHeight
            transformOrigin: Item.Top
            opacity: 0
            scale: 0.92
            blur: Theme.hiddenBlur
            visible: opacity > 0
            enabled: window.mode === "notification"
            onOpenRequested: {
                Activities.dismiss("notification");
                expandedView.selectTab("notifications");
                window.open = true;
            }
        }

        // Fixed-size content, revealed by the growing pill instead of being
        // squeezed by it.
        ExpandedView {
            id: expandedView
            anchors.top: parent.top
            anchors.topMargin: Theme.padding
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.expandedWidth - 2 * Theme.padding
            height: Theme.expandedHeight - 2 * Theme.padding
            transformOrigin: Item.Top
            opacity: 0
            scale: 0.92
            blur: Theme.hiddenBlur
            visible: opacity > 0
            enabled: window.expanded
        }
    }

    // Split island: the bubbles beside the pill. They only show while the
    // pill is collapsed, and tuck back into it when it opens or hides.
    readonly property bool bubblesAllowed: mode === "idle" || mode === "media" || mode === "alert" || mode === "claude"

    // Right: the runner-up activity, or the music still playing under an alert.
    readonly property var splitEntry: Activities.secondary
    readonly property bool splitMedia: !splitEntry && Media.playing && (mode === "alert" || mode === "claude")
    readonly property var splitStyle: splitMedia ? { icon: "music", color: Theme.text } : compact.styleFor(splitEntry)
    readonly property var splitTabs: ({ nowPlaying: "media", notification: "notifications", pomodoro: "timers", timerDone: "timers" })

    SideBubble {
        id: splitBubble
        anchors.left: pill.right
        anchors.leftMargin: 8
        y: Theme.topMargin
        transformOrigin: Item.Left
        shown: window.bubblesAllowed && (!!window.splitEntry || window.splitMedia)
        icon: window.splitStyle.icon
        tint: window.splitStyle.color
        onClicked: IslandState.openRequested(window.splitMedia ? "media" : (window.splitTabs[window.splitEntry.kind] ?? ""))
    }

    // Left: unread notifications, indigo while Do Not Disturb is on.
    SideBubble {
        id: statusBubble
        anchors.right: pill.left
        anchors.rightMargin: 8
        y: Theme.topMargin
        transformOrigin: Item.Right
        shown: window.bubblesAllowed && Notifications.count > 0
        icon: Notifications.doNotDisturb ? "moon" : "bell"
        tint: Notifications.doNotDisturb ? Theme.indigo : Theme.text
        label: Notifications.count > 99 ? "99+" : Notifications.count
        onClicked: IslandState.openRequested("notifications")
        HoverHandler { id: statusHover }
    }

    // Far left: workspaces, the focused one a long pill, the others dots.
    // Clicking a dot switches to it.
    SideBubble {
        id: workspacesBubble
        anchors.right: statusBubble.visible ? statusBubble.left : pill.left
        anchors.rightMargin: 8
        y: Theme.topMargin
        transformOrigin: Item.Right
        shown: window.bubblesAllowed
        HoverHandler { id: workspacesHover }
        extra: Row {
            spacing: 4
            Repeater {
                model: Hyprland.workspaces.values.filter(workspace => workspace.id > 0).sort((a, b) => a.id - b.id)

                Item {
                    required property var modelData
                    readonly property bool focused: Hyprland.focusedWorkspace === modelData
                    width: dot.width
                    height: Theme.compactHeight

                    Rectangle {
                        id: dot
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.focused ? 16 : 6
                        height: 6
                        radius: 3
                        color: parent.focused ? Theme.accent : Theme.textTertiary
                        Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springCurve } }
                        Behavior on color { ColorAnimation { duration: Theme.fadeDuration } }
                    }
                    TapHandler {
                        margin: 2
                        onTapped: parent.modelData.activate()
                    }
                }
            }
        }
    }

    // Hovering the workspaces bubble shows live previews under it. The
    // pointer can travel from the bubble to the previews without closing them.
    readonly property bool previewHovered: workspacesHover.hovered || workspacePreview.hovered
    property bool previewOpen: false
    onPreviewHoveredChanged: {
        if (previewHovered) { previewClose.stop(); previewOpenTimer.restart(); }
        else { previewOpenTimer.stop(); previewClose.restart(); }
    }
    onBubblesAllowedChanged: if (!bubblesAllowed) previewOpen = false
    Timer { id: previewOpenTimer; interval: 250; onTriggered: window.previewOpen = window.bubblesAllowed }
    Timer { id: previewClose; interval: Theme.hoverCloseDelay; onTriggered: window.previewOpen = false }

    WorkspacePreview {
        id: workspacePreview
        x: Math.max(8, (window.width - width) / 2)
        y: Theme.topMargin + Theme.compactHeight + 8
        shown: window.previewOpen
    }

    // Far right: CPU and memory at a glance; opens the Stats tab.
    SideBubble {
        id: statsBubble
        anchors.left: splitBubble.visible ? splitBubble.right : pill.right
        anchors.leftMargin: 8
        y: Theme.topMargin
        transformOrigin: Item.Left
        shown: window.bubblesAllowed
        icon: "barChart"
        tint: SystemStats.cpu >= 80 ? Theme.red : Theme.cyan
        label: Math.round(SystemStats.cpu) + "% · " + Math.round(SystemStats.memory) + "%"
        onClicked: IslandState.openRequested("stats")
        HoverHandler { id: statsHover }
    }

    // Hovering the notification or stats bubble opens that tab right under
    // the bubble instead of in the island.
    BubblePanel {
        id: notificationsPanel
        file: "NotificationsTab.qml"
        x: Math.max(8, Math.min(window.width - width - 8, statusBubble.x + statusBubble.width / 2 - width / 2))
        y: Theme.topMargin + Theme.compactHeight + 8
        anchorHovered: statusHover.hovered && statusBubble.shown
        allowed: window.bubblesAllowed
    }
    BubblePanel {
        id: statsPanel
        file: "StatsTab.qml"
        x: Math.max(8, Math.min(window.width - width - 8, statsBubble.x + statsBubble.width / 2 - width / 2))
        y: Theme.topMargin + Theme.compactHeight + 8
        anchorHovered: statsHover.hovered
        allowed: window.bubblesAllowed
    }

    // A hovered clipboard image, previewed to the right of the island.
    ClipboardPreview {
        anchors.left: pill.right
        anchors.leftMargin: 12
        anchors.top: pill.top
        item: window.expanded ? Clipboard.previewItem : null
    }
}
