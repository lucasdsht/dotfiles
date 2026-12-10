import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import "../theme"

// A real session lock: it uses the ext-session-lock-v1 protocol
// (same one hyprlock uses), so the screen stays locked and painted
// solid even if this process crashes or quickshell exits.
Scope {
    id: root

    property bool locked: false
    property string password: ""
    property string errorText: ""
    property bool authenticating: false
    property string currentTime: ""

    function lock() {
        if (root.locked) return
        password = ""
        errorText = ""
        sessionLock.locked = true
    }

    function tryUnlock() {
        if (password.length === 0 || authenticating) return
        authenticating = true
        errorText = ""
        pam.start()
    }

    // clock, refreshed every second
    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.currentTime = Qt.formatDateTime(new Date(), "hh:mm")
    }

    PamContext {
        id: pam

        // Uses the "login" PAM service by default. Recommended: create
        // /etc/pam.d/quickshell (see README step 4) and uncomment this.
        // config: "quickshell"

        onPamMessage: {
            // pam_unix's password prompt shows up as a required response;
            // just answer it with whatever is currently typed
            if (pam.responseRequired) {
                pam.respond(root.password)
            }
        }

        onCompleted: (result) => {
            authenticating = false

            if (result === PamResult.Success) {
                root.password = ""
                root.errorText = ""
                sessionLock.locked = false
            } else if (result === PamResult.MaxTries) {
                root.errorText = "Too many attempts"
                root.password = ""
            } else {
                root.errorText = "Incorrect password"
                root.password = ""
            }
        }

        onError: (error) => {
            authenticating = false
            root.errorText = "Auth error — check PAM config"
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: false

        onLockedChanged: {
            root.locked = sessionLock.locked
        }

        WlSessionLockSurface {
            id: surface

            Rectangle {
                anchors.fill: parent
                color: Colors.background

                Column {
                    anchors.centerIn: parent
                    spacing: 24
                    width: 340

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.currentTime
                        color: Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 56
                        font.weight: Font.Light
                    }

                    Rectangle {
                        width: parent.width
                        height: 48
                        radius: Colors.radiusSmall
                        color: Colors.surface
                        border.width: Colors.borderWidth
                        border.color: root.errorText.length > 0 ? Colors.danger : Colors.border

                        TextInput {
                            id: passwordInput
                            anchors.fill: parent
                            anchors.margins: 14
                            verticalAlignment: TextInput.AlignVCenter
                            color: Colors.text
                            font.family: Colors.fontFamily
                            font.pixelSize: 14
                            echoMode: TextInput.Password
                            enabled: !root.authenticating

                            onTextChanged: root.password = text
                            onAccepted: root.tryUnlock()

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.authenticating ? "Checking..." : "Password"
                                color: Colors.textMuted
                                font.family: Colors.fontFamily
                                font.pixelSize: 13
                                visible: passwordInput.text.length === 0
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.errorText
                        color: Colors.danger
                        visible: root.errorText.length > 0
                        font.family: Colors.fontFamily
                        font.pixelSize: 12
                    }
                }
            }

            // grab keyboard focus for this surface as soon as it exists
            Component.onCompleted: passwordInput.forceActiveFocus()
        }
    }
}
