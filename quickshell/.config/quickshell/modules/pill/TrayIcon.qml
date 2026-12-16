import Quickshell
import Quickshell.Widgets
import QtQuick
import "../../theme"

// A tray app's icon. Themed icon names the theme lacks would render as a
// magenta checkerboard, so those fall back to the app's first letter.
Item {
    id: root

    property var item: null
    property int size: 16

    implicitWidth: size
    implicitHeight: size

    readonly property string source: {
        const icon = root.item ? root.item.icon : ""
        if (!icon) return ""
        if (icon.startsWith("image://icon/")) {
            const [name, query] = icon.slice(13).split("?")
            if (name.startsWith("/")) return name                // a file path wrapped as an icon
            // apps can ship their own icon folder (IconThemePath), passed as ?path=
            const dir = (query || "").split("&").find(q => q.startsWith("path="))
            if (dir) return "file://" + decodeURIComponent(dir.slice(5)) + "/" + name + ".png"
            return Quickshell.iconPath(name, true)               // "" when the theme lacks it
        }
        return icon                                              // pixmap or path from the app
    }

    IconImage {
        id: img
        anchors.fill: parent
        source: root.source
        visible: root.source !== "" && status === Image.Ready
        asynchronous: true
    }

    Text {
        anchors.centerIn: parent
        visible: !img.visible
        text: root.item ? (root.item.title || root.item.id || "?").charAt(0).toUpperCase() : ""
        color: Colors.text
        font.family: Colors.fontFamily
        font.pixelSize: root.size * 0.75
        font.bold: true
    }
}
