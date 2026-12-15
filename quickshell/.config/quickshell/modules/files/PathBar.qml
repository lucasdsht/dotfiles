pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../theme"

// Back/forward/up, the path as clickable crumbs (Ctrl+L to type one), the git
// branch when inside a repo, search, and the view toggles.
Rectangle {
    id: root

    required property var fm
    signal done()

    implicitHeight: 56
    color: "transparent"

    property bool editing: false

    function focusSearch() { search.forceActiveFocus(); search.selectAll() }
    function editPath() {
        root.editing = true
        pathInput.text = root.fm.cwd
        pathInput.forceActiveFocus()
        pathInput.selectAll()
    }

    // "/home/me/dotfiles" -> [{ label: "~", path: "/home/me" }, { label: "dotfiles", ... }]
    readonly property var crumbs: {
        const cwd = root.fm.cwd
        const home = root.fm.home
        const out = []
        let rest = cwd
        if (cwd === home || cwd.startsWith(home + "/")) {
            out.push({ label: "~", path: home })
            rest = cwd.slice(home.length)
        } else {
            out.push({ label: "/", path: "/" })
        }
        let acc = out[0].path === "/" ? "" : home
        for (const part of rest.split("/").filter(s => s)) {
            acc += "/" + part
            out.push({ label: part, path: acc })
        }
        return out
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 6

        NavButton { glyph: String.fromCodePoint(0xF004D); enabledBtn: root.fm.backStack.length > 0; onClicked: root.fm.back() }
        NavButton { glyph: String.fromCodePoint(0xF0054); enabledBtn: root.fm.forwardStack.length > 0; onClicked: root.fm.forward() }
        NavButton { glyph: String.fromCodePoint(0xF005D); enabledBtn: root.fm.cwd !== "/"; onClicked: root.fm.up() }

        // crumbs / path editor
        Rectangle {
            Layout.fillWidth: true
            Layout.minimumWidth: 160
            Layout.preferredHeight: 36
            Layout.leftMargin: 4
            radius: 18
            color: Colors.surface
            clip: true

            Flickable {
                id: crumbFlick
                visible: !root.editing
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                contentWidth: crumbRow.implicitWidth
                contentX: Math.max(0, contentWidth - width)   // keep the end in view
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentWidth > width

                Row {
                    id: crumbRow
                    height: parent.height
                    spacing: 2

                    Repeater {
                        model: root.crumbs
                        delegate: Row {
                            id: crumb
                            required property var modelData
                            required property int index
                            readonly property bool last: index === root.crumbs.length - 1
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                visible: crumb.index > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: String.fromCodePoint(0xF0142)
                                color: Colors.textMuted
                                font.family: Colors.fontFamily
                                font.pixelSize: 13
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: crumbText.implicitWidth + 16
                                height: 28
                                radius: 14
                                color: crumbArea.containsMouse && !crumb.last ? Colors.surfaceAlt : "transparent"
                                Text {
                                    id: crumbText
                                    anchors.centerIn: parent
                                    text: crumb.modelData.label
                                    color: crumb.last ? Colors.text : Colors.textMuted
                                    font.family: Colors.fontFamily
                                    font.pixelSize: 13
                                    font.bold: crumb.last
                                }
                                MouseArea {
                                    id: crumbArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.fm.navigate(crumb.modelData.path)
                                    onDoubleClicked: if (crumb.last) root.editPath()
                                }
                            }
                        }
                    }
                }
            }

            TextInput {
                id: pathInput
                visible: root.editing
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                verticalAlignment: TextInput.AlignVCenter
                color: Colors.text
                selectionColor: Colors.accent
                selectedTextColor: Colors.background
                font.family: Colors.fontFamily
                font.pixelSize: 13
                clip: true
                Keys.onReturnPressed: accept()
                Keys.onEnterPressed: accept()
                Keys.onEscapePressed: { root.editing = false; root.done() }
                onActiveFocusChanged: if (!activeFocus) root.editing = false
                function accept() {
                    let p = text.trim().replace(/^~/, root.fm.home)
                    root.editing = false
                    if (p.length) root.fm.navigate(p)
                    root.done()
                }
            }
        }

        // git branch of the current folder
        Rectangle {
            visible: root.fm.branch !== ""
            Layout.preferredHeight: 28
            Layout.preferredWidth: branchRow.implicitWidth + 20
            radius: 14
            color: Qt.alpha(Colors.accent, 0.16)
            Row {
                id: branchRow
                anchors.centerIn: parent
                spacing: 6
                Text {
                    text: FileIcons.glyph("branch")
                    color: Colors.accent
                    font.family: Colors.fontFamily
                    font.pixelSize: 13
                }
                Text {
                    text: root.fm.branch
                    color: Colors.accent
                    font.family: Colors.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                }
            }
        }

        // search
        Rectangle {
            Layout.preferredWidth: search.activeFocus || root.fm.query ? 240 : 150
            Behavior on Layout.preferredWidth { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Layout.preferredHeight: 36
            radius: 18
            color: Colors.surface
            border.width: search.activeFocus ? 2 : 0
            border.color: Colors.accent

            Text {
                id: searchIcon
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: String.fromCodePoint(0xF0349)
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 14
            }

            TextInput {
                id: search
                anchors.left: searchIcon.right
                anchors.leftMargin: 8
                anchors.right: scope.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                color: Colors.text
                selectionColor: Colors.accent
                selectedTextColor: Colors.background
                font.family: Colors.fontFamily
                font.pixelSize: 12
                clip: true
                text: root.fm.query
                onTextChanged: if (root.fm.query !== text) root.fm.query = text
                Keys.onEscapePressed: { text = ""; root.done() }
                Keys.onReturnPressed: { if (root.fm.shown.length > 0) root.fm.selectOnly(0); root.done() }
                Keys.onDownPressed: { if (root.fm.shown.length > 0) root.fm.selectOnly(0); root.done() }
                Keys.onTabPressed: root.fm.recursive = !root.fm.recursive

                Text {
                    visible: search.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.fm.recursive ? "Search below" : "Filter"
                    color: Colors.textMuted
                    font: search.font
                }
            }

            // here / recursive (Tab while typing)
            Rectangle {
                id: scope
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: scopeText.implicitWidth + 16
                height: 28
                radius: 14
                color: root.fm.recursive ? Colors.accent : Colors.surfaceAlt
                Text {
                    id: scopeText
                    anchors.centerIn: parent
                    text: root.fm.recursive ? "deep" : "here"
                    color: root.fm.recursive ? Colors.background : Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 10
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.fm.recursive = !root.fm.recursive
                }
            }
        }

        NavButton {
            glyph: String.fromCodePoint(root.fm.viewMode === "grid" ? 0xF0279 : 0xF0570)
            onClicked: root.fm.viewMode = root.fm.viewMode === "grid" ? "list" : "grid"
        }
        NavButton {
            glyph: String.fromCodePoint(0xF0208)
            toggled: root.fm.showHidden
            onClicked: root.fm.showHidden = !root.fm.showHidden
        }
        NavButton {
            glyph: String.fromCodePoint(0xF10AB)   // dock-right: preview pane
            visible: root.fm.width >= 1000
            toggled: root.fm.showPreview
            onClicked: root.fm.showPreview = !root.fm.showPreview
        }
    }

    component NavButton: Rectangle {
        id: nb
        property string glyph
        property bool enabledBtn: true
        property bool toggled: false
        signal clicked()
        implicitWidth: 36
        implicitHeight: 36
        radius: 18
        color: toggled ? Qt.alpha(Colors.accent, 0.18) : nbArea.containsMouse && enabledBtn ? Colors.surface : "transparent"
        Text {
            anchors.centerIn: parent
            text: nb.glyph
            color: nb.toggled ? Colors.accent : nb.enabledBtn ? Colors.text : Qt.alpha(Colors.textMuted, 0.4)
            font.family: Colors.fontFamily
            font.pixelSize: 17
        }
        MouseArea {
            id: nbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: nb.enabledBtn ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (nb.enabledBtn) nb.clicked()
        }
    }
}
