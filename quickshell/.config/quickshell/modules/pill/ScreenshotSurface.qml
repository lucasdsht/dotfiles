pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../theme"

// Screenshot picker: region / window / screen, an optional delay, and whether
// to save a file (it's always copied to the clipboard). Left/right choose,
// Enter takes it, Esc closes. The capture itself is scripts/screenshot.sh.
Item {
    id: root

    signal done()

    implicitWidth: 400
    implicitHeight: col.implicitHeight + 32

    property int selectedIndex: 0
    property int delay: 0
    property bool save: true

    readonly property string script: Quickshell.shellDir + "/scripts/screenshot.sh"

    readonly property var modes: [
        { id: "region", label: "Region", icon: 0xF0489 /* dashed selection */, hint: "drag an area" },
        { id: "window", label: "Window", icon: 0xF0614 /* window outline */,  hint: "click a window" },
        { id: "screen", label: "Screen", icon: 0xF0379 /* monitor */,        hint: "whole display" }
    ]

    function reset() {
        root.selectedIndex = 0
        keys.forceActiveFocus()
    }

    // Close the pill first, then shoot once it has shrunk out of the way
    property var pending: []
    function take(i) {
        const m = root.modes[i]
        if (!m) return
        root.pending = ["bash", root.script, m.id, "--delay", String(root.delay)]
                       .concat(root.save ? [] : ["--no-save"])
        root.done()
        launch.restart()
    }
    Timer {
        id: launch
        interval: 350
        onTriggered: Quickshell.execDetached(root.pending)
    }

    Item {
        id: keys
        focus: true
        Keys.onLeftPressed: root.selectedIndex = Math.max(0, root.selectedIndex - 1)
        Keys.onRightPressed: root.selectedIndex = Math.min(root.modes.length - 1, root.selectedIndex + 1)
        Keys.onReturnPressed: root.take(root.selectedIndex)
        Keys.onEnterPressed: root.take(root.selectedIndex)
        Keys.onEscapePressed: root.done()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_D) { root.delay = root.delay === 0 ? 3 : root.delay === 3 ? 5 : 0; event.accepted = true }
            else if (event.key === Qt.Key_S) { root.save = !root.save; event.accepted = true }
        }
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: root.modes
                delegate: Rectangle {
                    id: modeBtn
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.selectedIndex

                    Layout.fillWidth: true
                    Layout.preferredHeight: 92
                    radius: 22
                    color: selected ? Colors.accent : modeArea.containsMouse ? Colors.surfaceAlt : Colors.surface
                    Behavior on color { ColorAnimation { duration: 140 } }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: String.fromCodePoint(modeBtn.modelData.icon)
                            color: modeBtn.selected ? Colors.background : Colors.text
                            font.family: Colors.fontFamily
                            font.pixelSize: 26
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modeBtn.modelData.label
                            color: modeBtn.selected ? Colors.background : Colors.text
                            font.family: Colors.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modeBtn.modelData.hint
                            color: modeBtn.selected ? Qt.alpha(Colors.background, 0.7) : Colors.textMuted
                            font.family: Colors.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: modeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = modeBtn.index
                        onClicked: root.take(modeBtn.index)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "Delay"
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 11
                Layout.rightMargin: 2
            }

            Repeater {
                model: [0, 3, 5]
                delegate: Chip {
                    required property int modelData
                    label: modelData === 0 ? "none" : modelData + "s"
                    on: root.delay === modelData
                    onClicked: root.delay = modelData
                }
            }

            Item { Layout.fillWidth: true }

            Chip {
                label: root.save ? "Save + copy" : "Copy only"
                on: root.save
                onClicked: root.save = !root.save
            }
        }
    }

    component Chip: Rectangle {
        id: chip
        property string label
        property bool on: false
        signal clicked()
        implicitWidth: chipText.implicitWidth + 22
        implicitHeight: 28
        radius: 14
        color: on ? Qt.alpha(Colors.accent, 0.2) : chipArea.containsMouse ? Colors.surfaceAlt : Colors.surface
        border.width: on ? 1 : 0
        border.color: Colors.accent
        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            color: chip.on ? Colors.accent : Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 11
            font.bold: chip.on
        }
        MouseArea {
            id: chipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }
}
