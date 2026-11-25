pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Game mode through hypr/scripts/GameMode.sh. On while Hyprland's animations
// are off, which is how the script leaves them.
QtObject {
    id: root

    property bool active: false

    function toggle() {
        active = !active;
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/GameMode.sh"]);
        recheck.restart();
    }

    property Process probe: Process {
        command: ["hyprctl", "getoption", "animations:enabled", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.active = JSON.parse(text).bool === false;
                } catch (e) {}
            }
        }
    }

    // Confirms the state after a toggle settles, and catches the keybind.
    property Timer recheck: Timer {
        interval: 1200
        onTriggered: root.probe.running = true
    }

    property Timer poll: Timer {
        interval: 5000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.probe.running = true
    }
}
