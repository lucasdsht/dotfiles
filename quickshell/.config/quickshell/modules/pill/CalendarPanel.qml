pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../theme"

// Month grid (Monday first) with dots on days that have events, and the
// selected day's events below. Scroll or the arrows change month; clicking
// the day's title opens it in Google Calendar, + opens a new event there.
Item {
    id: root

    implicitWidth: 300
    implicitHeight: col.implicitHeight

    // today, kept fresh across midnight
    property date today: new Date()
    Timer {
        interval: 60 * 1000
        running: true
        repeat: true
        onTriggered: {
            const now = new Date()
            if (now.getDate() !== root.today.getDate()) root.today = now
        }
    }

    property int year: today.getFullYear()
    property int month: today.getMonth()          // 0-11
    property date selected: today

    function reset() {
        root.today = new Date()
        root.year = root.today.getFullYear()
        root.month = root.today.getMonth()
        root.selected = root.today
        CalendarData.refresh()
    }
    function shift(n) {
        const d = new Date(root.year, root.month + n, 1)
        root.year = d.getFullYear()
        root.month = d.getMonth()
    }
    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
    }

    // 42 days starting on the Monday on/before the 1st
    readonly property var days: {
        const first = new Date(root.year, root.month, 1)
        const offset = (first.getDay() + 6) % 7
        const out = []
        for (let i = 0; i < 42; i++) out.push(new Date(root.year, root.month, 1 - offset + i))
        return out
    }

    readonly property var palette: [Colors.accent, Colors.success, Colors.warning, Colors.danger]
    function calColor(i) { return root.palette[(i || 0) % root.palette.length] }

    function gcalDay(d) {
        return "https://calendar.google.com/calendar/r/day/" + d.getFullYear() + "/" + (d.getMonth() + 1) + "/" + d.getDate()
    }
    function gcalNew(d) {
        const pad = n => (n < 10 ? "0" : "") + n
        const ymd = x => x.getFullYear() + pad(x.getMonth() + 1) + pad(x.getDate())
        const next = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1)
        return "https://calendar.google.com/calendar/r/eventedit?dates=" + ymd(d) + "/" + ymd(next)
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 8

        // ---- month header ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Row {
                Layout.leftMargin: 4
                spacing: 6
                Text {
                    text: Qt.formatDate(new Date(root.year, root.month, 1), "MMMM")
                    color: Colors.text
                    font.family: Colors.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.ExtraBold
                }
                Text {
                    text: root.year
                    color: Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }
            }
            Item { Layout.fillWidth: true }

            SmallButton {
                visible: root.year !== root.today.getFullYear() || root.month !== root.today.getMonth()
                label: "Today"
                onClicked: root.reset()
            }
            SmallButton { icon: Icons.chevronLeft; onClicked: root.shift(-1) }
            SmallButton { icon: Icons.chevron; onClicked: root.shift(1) }
        }

        // ---- weekdays ----
        Row {
            Layout.fillWidth: true
            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                delegate: Text {
                    required property string modelData
                    required property int index
                    width: col.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: index >= 5 ? Qt.alpha(Colors.textMuted, 0.6) : Colors.textMuted
                    font.family: Colors.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }
            }
        }

        // ---- days ----
        Grid {
            id: grid
            Layout.fillWidth: true
            columns: 7

            Repeater {
                model: root.days
                delegate: Item {
                    id: cell
                    required property var modelData
                    readonly property date day: modelData
                    readonly property bool inMonth: day.getMonth() === root.month
                    readonly property bool isToday: root.sameDay(day, root.today)
                    readonly property bool isSelected: root.sameDay(day, root.selected)
                    readonly property var dayEvents: CalendarData.on(day)

                    width: grid.width / 7
                    height: 35

                    Rectangle {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -2
                        width: 28; height: 28; radius: 14
                        color: cell.isToday ? Colors.accent
                             : cellArea.containsMouse ? Qt.alpha(Colors.text, 0.08) : "transparent"
                        border.width: cell.isSelected && !cell.isToday ? 1.5 : 0
                        border.color: Colors.accent
                    }

                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -2
                        text: cell.day.getDate()
                        color: cell.isToday ? Colors.background
                             : !cell.inMonth ? Qt.alpha(Colors.textMuted, 0.35)
                             : Colors.text
                        font.family: Colors.fontFamily
                        font.pixelSize: 12
                        font.weight: cell.isToday || cell.isSelected ? Font.ExtraBold : Font.Medium
                    }

                    // up to three dots, one per event, in the calendar's color
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        spacing: 2
                        Repeater {
                            model: cell.dayEvents.slice(0, 3)
                            delegate: Rectangle {
                                required property var modelData
                                width: 4; height: 4; radius: 2
                                color: root.calColor(modelData.calendar)
                                opacity: cell.inMonth ? 1 : 0.4
                            }
                        }
                    }

                    MouseArea {
                        id: cellArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selected = cell.day
                            if (!cell.inMonth) { root.year = cell.day.getFullYear(); root.month = cell.day.getMonth() }
                        }
                    }
                }
            }

            WheelHandler {
                onWheel: event => root.shift(event.angleDelta.y > 0 ? -1 : 1)
            }
        }

        // ---- the selected day ----
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Qt.alpha(Colors.textMuted, 0.15)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                text: root.sameDay(root.selected, root.today) ? "Today"
                    : Qt.formatDate(root.selected, "dddd d MMMM")
                color: dayTitleArea.containsMouse ? Colors.accent : Colors.text
                font.family: Colors.fontFamily
                font.pixelSize: 12
                font.weight: Font.ExtraBold
                MouseArea {
                    id: dayTitleArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Qt.openUrlExternally(root.gcalDay(root.selected))
                }
            }
            SmallButton {
                visible: CalendarData.configured
                icon: Icons.add
                onClicked: Qt.openUrlExternally(root.gcalNew(root.selected))
            }
        }

        // events, or how to link a calendar
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: CalendarData.on(root.selected).slice(0, 4)
                delegate: RowLayout {
                    id: evRow
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 3
                        Layout.fillHeight: true
                        radius: 1.5
                        color: root.calColor(evRow.modelData.calendar)
                    }
                    Text {
                        Layout.preferredWidth: 42
                        text: evRow.modelData.allDay ? "all day" : Qt.formatTime(evRow.modelData.startDate, "hh:mm")
                        color: Colors.textMuted
                        font.family: Colors.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: evRow.modelData.title
                            elide: Text.ElideRight
                            color: Colors.text
                            font.family: Colors.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: evRow.modelData.location || ""
                            elide: Text.ElideRight
                            color: Colors.textMuted
                            font.family: Colors.fontFamily
                            font.pixelSize: 10
                        }
                    }
                }
            }

            Text {
                Layout.leftMargin: 4
                visible: CalendarData.on(root.selected).length > 4
                text: "+" + (CalendarData.on(root.selected).length - 4) + " more"
                color: Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            Text {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                visible: CalendarData.on(root.selected).length === 0
                wrapMode: Text.Wrap
                text: CalendarData.error !== "" ? CalendarData.error
                    : !CalendarData.configured ? "Link Google Calendar: put its secret iCal address in ~/.local/share/quickshell/calendars.conf"
                    : "No events"
                color: CalendarData.error !== "" ? Colors.danger : Colors.textMuted
                font.family: Colors.fontFamily
                font.pixelSize: 11
            }
        }
    }

    component SmallButton: Rectangle {
        id: sb
        property string icon: ""
        property string label: ""
        signal clicked()
        implicitWidth: label !== "" ? sbText.implicitWidth + 16 : 26
        implicitHeight: 26
        radius: 13
        color: sbArea.containsMouse ? Qt.alpha(Colors.text, 0.1) : "transparent"
        Text {
            id: sbText
            anchors.centerIn: parent
            text: sb.label !== "" ? sb.label : sb.icon
            color: sbArea.containsMouse ? Colors.accent : Colors.textMuted
            font.family: Colors.fontFamily
            font.pixelSize: sb.label !== "" ? 11 : 14
            font.weight: Font.DemiBold
        }
        MouseArea {
            id: sbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: sb.clicked()
        }
    }
}
