pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import "../../theme"

// A tray app's menu, drawn inside the pill: separators, check/radio items,
// submenus (opened in place, with a back row). Up/down move, Enter or Right
// opens, Left or Backspace goes back, Esc closes.
Item {
    id: root

    property var item: null          // the StatusNotifierItem
    signal done()

    // submenus entered so far; the menu shown is the last one, or the root
    property var stack: []
    readonly property var current: stack.length > 0 ? stack[stack.length - 1] : (item ? item.menu : null)
    property int selectedIndex: -1

    implicitWidth: 300
    implicitHeight: col.implicitHeight + 24

    function reset() {
        root.stack = []
        root.selectedIndex = -1
        keys.forceActiveFocus()
    }

    // GTK/Qt menus mark the mnemonic with "_" or "&"
    function clean(t) { return (t || "").replace(/_(?!_)/g, "").replace(/__/g, "_").replace(/&(?!&)/g, "") }

    function enter(entry) {
        root.stack = root.stack.concat([entry])
        root.selectedIndex = -1
    }
    function back() {
        if (root.stack.length === 0) return root.done()
        root.stack = root.stack.slice(0, -1)
        root.selectedIndex = -1
    }
    function activate(entry) {
        if (!entry || entry.isSeparator || !entry.enabled) return
        if (entry.hasChildren) return root.enter(entry)
        entry.triggered()
        root.done()
    }

    // keyboard moves skip separators and disabled entries
    function move(step) {
        const list = opener.children.values
        let i = root.selectedIndex
        for (let n = 0; n < list.length; n++) {
            i = (i + step + list.length) % list.length
            if (!list[i].isSeparator && list[i].enabled) { root.selectedIndex = i; return }
        }
    }

    onItemChanged: if (!root.item) root.done()   // app quit while its menu was open

    QsMenuOpener {
        id: opener
        menu: root.current
    }

    Item {
        id: keys
        focus: true
        Keys.onUpPressed: root.move(-1)
        Keys.onDownPressed: root.move(1)
        Keys.onReturnPressed: root.activate(opener.children.values[root.selectedIndex])
        Keys.onEnterPressed: root.activate(opener.children.values[root.selectedIndex])
        Keys.onRightPressed: {
            const e = opener.children.values[root.selectedIndex]
            if (e && e.hasChildren) root.enter(e)
        }
        Keys.onLeftPressed: root.back()
        Keys.onEscapePressed: root.done()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Backspace) { root.back(); event.accepted = true }
        }
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 2

        // header: app icon + name, or a back row inside a submenu
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            Layout.bottomMargin: 4
            radius: 12
            color: root.stack.length > 0 && headerArea.containsMouse ? Colors.surfaceAlt : "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 10

                Text {
                    visible: root.stack.length > 0
                    text: Icons.back
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 15
                }
                TrayIcon {
                    visible: root.stack.length === 0
                    item: root.item
                    size: 18
                }
                Text {
                    Layout.fillWidth: true
                    text: root.stack.length > 0 ? root.clean(root.stack[root.stack.length - 1].text)
                                                : root.item ? (root.item.tooltipTitle || root.item.title || root.item.id) : ""
                    elide: Text.ElideRight
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }
            }

            MouseArea {
                id: headerArea
                anchors.fill: parent
                enabled: root.stack.length > 0
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.back()
            }
        }

        Text {
            visible: opener.children.values.length === 0
            Layout.fillWidth: true
            Layout.margins: 8
            text: "This app has no menu"
            color: Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: 12
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 420)
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            model: opener.children
            currentIndex: root.selectedIndex

            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property var entry: modelData
                readonly property bool selected: index === root.selectedIndex

                width: list.width
                height: entry.isSeparator ? 11 : 34

                Rectangle {
                    visible: row.entry.isSeparator
                    anchors.centerIn: parent
                    width: parent.width - 16
                    height: 1
                    color: Qt.alpha(Colors.textMuted, 0.2)
                }

                Rectangle {
                    visible: !row.entry.isSeparator
                    anchors.fill: parent
                    radius: 12
                    color: row.selected ? Colors.surfaceAlt : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10
                        opacity: row.entry.enabled ? 1 : 0.4

                        // check / radio state, or the entry's icon
                        Text {
                            visible: row.entry.buttonType !== QsMenuButtonType.None
                            text: row.entry.buttonType === QsMenuButtonType.RadioButton
                                  ? (row.entry.checkState === Qt.Checked ? Icons.radioOn : Icons.radioOff)
                                  : (row.entry.checkState === Qt.Checked ? Icons.checkOn : Icons.checkOff)
                            color: row.entry.checkState === Qt.Checked ? Colors.accent : Colors.textMuted
                            font.family: Colors.fontFamily
                            font.pixelSize: 15
                        }
                        IconImage {
                            visible: row.entry.buttonType === QsMenuButtonType.None && row.entry.icon !== "" && status === Image.Ready
                            source: row.entry.icon
                            implicitSize: 16
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.clean(row.entry.text)
                            elide: Text.ElideRight
                            color: Colors.text
                            font.family: Colors.fontFamily
                            font.pixelSize: 12
                        }

                        Text {
                            visible: row.entry.hasChildren
                            text: Icons.chevron
                            color: Colors.textMuted
                            font.family: Colors.fontFamily
                            font.pixelSize: 14
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: row.entry.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onEntered: if (row.entry.enabled) root.selectedIndex = row.index
                        onClicked: root.activate(row.entry)
                    }
                }
            }
        }
    }
}
