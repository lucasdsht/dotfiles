import Quickshell.Io
import QtQuick

Item {
    id: root

    property string uptimeText: "—"
    property real cpuUsage: 0
    property real ramUsage: 0
    property real diskUsage: 0

    // Poll only while something is showing the stats
    property bool active: true

    Timer {
        interval: 3000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            ramProc.running = true
            diskProc.running = true
            cpuProc.running = true
            uptimeProc.running = true
        }
    }

    Process {
        id: ramProc
        command: ["bash", "-c", "free | awk '/Mem:/{printf \"%.0f\", $3/$2*100}'"]
        stdout: StdioCollector {
            onStreamFinished: root.ramUsage = parseFloat(text) || 0
        }
    }

    Process {
        id: diskProc
        command: ["bash", "-c", "df --output=pcent / | tail -1 | tr -d '% '"]
        stdout: StdioCollector {
            onStreamFinished: root.diskUsage = parseFloat(text) || 0
        }
    }

    Process {
        id: cpuProc
        command: ["bash", "-c", "vmstat 1 2 | tail -1 | awk '{print 100-$15}'"]
        stdout: StdioCollector {
            onStreamFinished: root.cpuUsage = parseFloat(text) || 0
        }
    }

    Process {
        id: uptimeProc
        command: [
            "awk", "{d=int($1/86400); h=int(($1%86400)/3600); m=int(($1%3600)/60); " +
            "printf \"%dd %dh %dm\", d, h, m}", "/proc/uptime"
        ]
        stdout: StdioCollector {
            onStreamFinished: root.uptimeText = text.trim()
        }
    }
}
