pragma Singleton

import QtQuick
import Quickshell.Io
import Quickshell.Services.Pam

// Session lock state and PAM authentication, ported from Nebula's lockscreen.
// LockWindow shows the lock while `locked` is true. Lock with
// `qs ipc call lock lock` or `loginctl lock-session` (hypridle's lock_cmd).
// There is deliberately no IPC unlock: only a correct password unlocks.
QtObject {
    id: root

    property bool locked: false
    property bool unlocking: false      // password accepted, fade-out running
    property bool failed: false
    property string message: ""
    readonly property bool checking: pam.active

    property string secret: ""

    signal failedAttempt()

    function lock() {
        if (locked)
            return;
        failed = false;
        message = "";
        unlocking = false;
        locked = true;
    }

    function submit(password) {
        if (!locked || unlocking || pam.active || password === "")
            return;
        failed = false;
        message = "";
        secret = password;
        pam.start();
    }

    property PamContext pam: PamContext {
        id: pam

        config: "login"

        onPamMessage: {
            if (responseRequired) {
                respond(root.secret);
                root.secret = "";
            }
        }

        onCompleted: result => {
            root.secret = "";
            if (result === PamResult.Success) {
                root.unlocking = true;
                finishTimer.restart();
                return;
            }
            root.failed = true;
            root.message = result === PamResult.MaxTries ? "Too many attempts"
                         : result === PamResult.Error ? "Authentication error"
                         : "Wrong password";
            root.failedAttempt();
        }

        onError: {
            root.secret = "";
            root.failed = true;
            root.message = "Authentication error";
            root.failedAttempt();
        }
    }

    // Lets LockWindow fade out before the session lock is released.
    property Timer finishTimer: Timer {
        id: finishTimer
        interval: 320
        onTriggered: {
            root.unlocking = false;
            root.locked = false;
        }
    }

    property IpcHandler ipc: IpcHandler {
        target: "lock"

        function lock(): void { root.lock(); }
        function isLocked(): bool { return root.locked; }
    }
}
