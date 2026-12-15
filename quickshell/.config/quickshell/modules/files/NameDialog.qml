import QtQuick
import QtQuick.Layouts
import "../../theme"

// Small "Rename" / "New folder" prompt over the window.
// Enter confirms, Esc cancels. Refuses empty names, "/" and names already used.
Item {
    id: root

    required property var fm
    signal closed()

    anchors.fill: parent
    visible: false

    property string title: ""
    property string original: ""
    property var acceptFn: null

    // stemEnd: select the name without its extension (-1 = select all)
    function ask(title, initial, accept, stemEnd) {
        root.title = title
        root.original = title === "Rename" ? initial : ""
        root.acceptFn = accept
        input.text = initial
        root.visible = true
        input.forceActiveFocus()
        if (stemEnd !== undefined && stemEnd > 0) input.select(0, stemEnd)
        else input.selectAll()
    }

    function close() { root.visible = false; root.closed() }

    readonly property string error: {
        const n = input.text.trim()
        if (n.length === 0) return " "
        if (n.includes("/")) return "Names can't contain /"
        if (n === "." || n === "..") return "Not a valid name"
        if (n !== root.original && root.fm.exists(n)) return "Something here is already called that"
        return ""
    }

    function accept() {
        const n = input.text.trim()
        if (root.error !== "") return
        if (n !== root.original && root.acceptFn) root.acceptFn(n)
        root.close()
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha("#000000", 0.35)
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Rectangle {
        anchors.centerIn: parent
        width: 400
        height: col.implicitHeight + 40
        radius: 22
        color: Colors.background
        border.width: 1
        border.color: Qt.alpha(Colors.border, 0.6)

        MouseArea { anchors.fill: parent }   // don't close when clicking inside

        ColumnLayout {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 20
            spacing: 12

            Text {
                text: root.title
                color: Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 15
                font.bold: true
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: 22
                color: Colors.surface
                border.width: 2
                border.color: root.error.trim() !== "" ? Colors.danger : Colors.accent

                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    verticalAlignment: TextInput.AlignVCenter
                    color: Colors.text
                    selectionColor: Colors.accent
                    selectedTextColor: Colors.background
                    font.family: Colors.fontFamily
                    font.pixelSize: 14
                    clip: true
                    Keys.onReturnPressed: root.accept()
                    Keys.onEnterPressed: root.accept()
                    Keys.onEscapePressed: root.close()
                }
            }

            Text {
                Layout.leftMargin: 6
                visible: root.error.trim() !== ""
                text: root.error
                color: Colors.danger
                font.family: Colors.fontFamily
                font.pixelSize: 11
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Item { Layout.fillWidth: true }
                DialogButton { label: "Cancel"; onClicked: root.close() }
                DialogButton { label: root.title === "Rename" ? "Rename" : "Create"; primary: true
                               enabledBtn: root.error === ""; onClicked: root.accept() }
            }
        }
    }

    component DialogButton: Rectangle {
        id: btn
        property string label
        property bool primary: false
        property bool enabledBtn: true
        signal clicked()
        Layout.preferredWidth: btnText.implicitWidth + 36
        Layout.preferredHeight: 38
        radius: 19
        color: primary ? (enabledBtn ? Colors.accent : Qt.alpha(Colors.accent, 0.35))
                       : btnArea.containsMouse ? Colors.surfaceAlt : Colors.surface
        Text {
            id: btnText
            anchors.centerIn: parent
            text: btn.label
            color: btn.primary ? Colors.background : Colors.text
            font.family: Colors.fontFamily
            font.pixelSize: 12
            font.bold: btn.primary
        }
        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (btn.enabledBtn) btn.clicked()
        }
    }
}
