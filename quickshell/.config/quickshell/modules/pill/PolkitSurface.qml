import QtQuick
import QtQuick.Layouts
import "../../theme"

// Password prompt when an app asks for admin rights (polkit). The shell is
// the polkit agent (shell.qml), and opens this in the pill of the focused
// screen. Enter authenticates, Esc or a click outside cancels. A wrong
// password shakes the field and asks again.
Item {
    id: root

    property var flow: null     // the PolkitAgent's current AuthFlow

    signal done()

    implicitWidth: 440
    implicitHeight: layout.implicitHeight + 40

    property bool reveal: false
    property bool busy: false
    property string error: ""

    function reset() {
        input.text = ""
        root.reveal = false
        root.busy = false
        root.error = ""
        input.forceActiveFocus()
    }

    function submit() {
        if (!root.flow || input.text.length === 0 || root.busy) return
        root.error = ""
        root.busy = true
        root.flow.submit(input.text)
    }

    Connections {
        target: root.flow
        function onAuthenticationFailed() {
            root.busy = false
            root.error = "Wrong password, try again"
            input.text = ""
            shake.restart()
            input.forceActiveFocus()
        }
        // polkit asks again (after a failure, or for a second step)
        function onIsResponseRequiredChanged() {
            if (root.flow && root.flow.isResponseRequired) {
                root.busy = false
                input.forceActiveFocus()
            }
        }
    }

    // "Password: " -> "Password"
    readonly property string prompt: {
        const p = root.flow ? String(root.flow.inputPrompt || "").trim().replace(/:$/, "") : ""
        return p !== "" ? p : "Password"
    }
    readonly property string supplementary: root.flow ? (root.flow.supplementaryMessage || "") : ""

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 20
        spacing: 14

        // title
        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            Rectangle {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                Layout.alignment: Qt.AlignTop
                radius: 22
                color: Qt.alpha(root.error !== "" ? Colors.danger : Colors.accent, 0.18)
                Behavior on color { ColorAnimation { duration: 150 } }
                Text {
                    anchors.centerIn: parent
                    text: Icons.shieldLock
                    color: root.error !== "" ? Colors.danger : Colors.accent
                    font.family: Colors.fontFamily
                    font.pixelSize: 21
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    text: "Authentication required"
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.ExtraBold
                }
                Text {
                    Layout.fillWidth: true
                    text: root.flow ? root.flow.message : ""
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    lineHeight: 1.15
                }
            }
        }

        // password field
        Rectangle {
            id: field
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            radius: 26
            color: Colors.surface
            border.width: 2
            border.color: root.error !== "" ? Colors.danger
                        : input.activeFocus ? Colors.accent : "transparent"
            Behavior on border.color { ColorAnimation { duration: 150 } }

            transform: Translate { id: shakeX }
            SequentialAnimation {
                id: shake
                NumberAnimation { target: shakeX; property: "x"; to: -12; duration: 50 }
                NumberAnimation { target: shakeX; property: "x"; to: 10; duration: 60 }
                NumberAnimation { target: shakeX; property: "x"; to: -6; duration: 60 }
                NumberAnimation { target: shakeX; property: "x"; to: 3; duration: 50 }
                NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 40 }
            }

            Text {
                id: lockIcon
                anchors.left: parent.left
                anchors.leftMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                text: Icons.lock
                color: input.activeFocus ? Colors.accent : Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 16
            }

            TextInput {
                id: input
                anchors.left: lockIcon.right
                anchors.leftMargin: 12
                anchors.right: eye.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                color: Colors.text
                selectionColor: Colors.accent
                selectedTextColor: Colors.background
                font.family: Colors.fontFamily
                font.pixelSize: 16
                // polkit says whether the answer may be shown (e.g. not a password)
                readonly property bool shown: root.reveal || (!!root.flow && root.flow.responseVisible)
                font.letterSpacing: shown ? 0 : 2
                echoMode: shown ? TextInput.Normal : TextInput.Password
                passwordCharacter: "•"
                clip: true
                enabled: !root.busy

                Keys.onReturnPressed: root.submit()
                Keys.onEnterPressed: root.submit()
                Keys.onEscapePressed: root.done()
                onTextChanged: if (text.length > 0) root.error = ""

                Text {
                    visible: input.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.busy ? "Checking…" : root.prompt
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 16
                }
            }

            // show / hide
            Rectangle {
                id: eye
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 36; height: 36; radius: 18
                color: eyeArea.containsMouse ? Colors.surfaceAlt : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: root.reveal ? Icons.eyeOff : Icons.eye
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 17
                }
                MouseArea {
                    id: eyeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.reveal = !root.reveal; input.forceActiveFocus() }
                }
            }
        }

        // error, or what polkit wants to tell you
        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 6
            visible: text !== ""
            text: root.error !== "" ? root.error : root.supplementary
            wrapMode: Text.Wrap
            color: root.error !== "" || (root.flow && root.flow.supplementaryIsError) ? Colors.danger : Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        // buttons
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // what's being asked for, for the curious
            Text {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                text: root.flow ? root.flow.actionId : ""
                elide: Text.ElideMiddle
                color: Qt.alpha(Colors.textMuted, 0.7)
                font.family: Colors.fontFamily
                font.pixelSize: 10
            }

            Rectangle {
                Layout.preferredWidth: cancelLabel.implicitWidth + 36
                Layout.preferredHeight: 40
                radius: 20
                color: cancelArea.containsMouse ? Colors.surfaceAlt : Colors.surface
                Text {
                    id: cancelLabel
                    anchors.centerIn: parent
                    text: "Cancel"
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: cancelArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.done()
                }
            }

            Rectangle {
                readonly property bool ready: input.text.length > 0 && !root.busy
                Layout.preferredWidth: okLabel.implicitWidth + 40
                Layout.preferredHeight: 40
                radius: 20
                color: ready ? Colors.accent : Qt.alpha(Colors.accent, 0.35)
                Behavior on color { ColorAnimation { duration: 150 } }
                Text {
                    id: okLabel
                    anchors.centerIn: parent
                    text: root.busy ? "Checking…" : "Authenticate"
                    color: Colors.background
                    font.family: Colors.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: parent.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.submit()
                }
            }
        }
    }
}
