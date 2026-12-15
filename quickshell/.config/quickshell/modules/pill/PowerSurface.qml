pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "../../theme"

// Lock / suspend / logout / reboot / power off. Left-right to move, enter to run.
Item {
    id: root

    signal done()

    implicitWidth: actions.implicitWidth + 28
    implicitHeight: 84

    property int selectedIndex: 0

    readonly property var items: [
        { icon: Icons.lock,    label: "Lock",     cmd: ["qs", "ipc", "call", "lockscreen", "lock"] },
        { icon: Icons.sleep,   label: "Suspend",  cmd: ["systemctl", "suspend"] },
        { icon: Icons.logout,  label: "Log out",  cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
        { icon: Icons.restart, label: "Reboot",   cmd: ["systemctl", "reboot"] },
        { icon: Icons.power,   label: "Shut down", cmd: ["systemctl", "poweroff"], danger: true }
    ]

    function reset() {
        root.selectedIndex = 0
        keys.forceActiveFocus()
    }

    function run(i) {
        const item = root.items[i]
        if (!item) return
        root.done()
        Quickshell.execDetached(item.cmd)
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onLeftPressed: root.selectedIndex = Math.max(0, root.selectedIndex - 1)
        Keys.onRightPressed: root.selectedIndex = Math.min(root.items.length - 1, root.selectedIndex + 1)
        Keys.onReturnPressed: root.run(root.selectedIndex)
        Keys.onEnterPressed: root.run(root.selectedIndex)
        Keys.onEscapePressed: root.done()
    }

    Row {
        id: actions
        anchors.centerIn: parent
        spacing: 8

        Repeater {
            model: root.items

            delegate: Rectangle {
                id: btn
                required property var modelData
                required property int index
                readonly property bool selected: index === root.selectedIndex

                width: 56
                height: 56
                radius: 18
                color: selected ? (modelData.danger ? Colors.danger : Colors.accent) : Colors.surface
                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    anchors.centerIn: parent
                    text: btn.modelData.icon
                    color: btn.selected ? Colors.background : Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 22
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.selectedIndex = btn.index
                    onClicked: root.run(btn.index)
                }
            }
        }
    }
}
