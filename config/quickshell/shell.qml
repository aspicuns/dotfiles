import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root

    property int volLevel: 0
    property bool volMuted: false
    property int batLevel: 100
    property string powerMode: "eco"
    property string clockText: Qt.formatDateTime(new Date(), "hh:mm")
    property bool powerMenuOpen: false

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            clockText = Qt.formatDateTime(new Date(), "hh:mm")
            volProc.running = true
            batProc.running = true
            powerProc.running = true
        }
    }

    // Instant volume refresh on PipeWire/PulseAudio sink events
    Process {
        id: volEvents
        running: true
        command: ["sh", "-c", "pactl subscribe | grep --line-buffered -E \"Event 'change' on sink|Event 'new' on sink\""]
        stdout: SplitParser {
            onRead: data => {
                volProc.running = true
            }
        }
    }

    Process {
        id: volProc
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{v=int($2*100+0.5); m=($3==\"[MUTED]\")?1:0; printf \"%d %d\", v, m}'"]
        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split(" ")
                if (parts.length >= 2) {
                    const v = parseInt(parts[0])
                    const m = parseInt(parts[1]) === 1
                    if (!isNaN(v)) root.volLevel = v
                    root.volMuted = m
                    volCanvas.requestPaint()
                }
            }
        }
    }

    Process {
        id: batProc
        command: ["sh", "-c", "cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1"]
        stdout: SplitParser {
            onRead: data => {
                const b = parseInt(data.trim())
                if (!isNaN(b)) {
                    root.batLevel = b
                    batCanvas.requestPaint()
                }
            }
        }
    }

    Process {
        id: powerProc
        command: ["powerprofilesctl", "get"]
        stdout: SplitParser {
            onRead: data => {
                const t = data.trim()
                if (t === "power-saver") root.powerMode = "eco"
                else if (t === "balanced" || t === "performance") root.powerMode = t
            }
        }
    }

    Process { id: actionProc }

    PanelWindow {
        id: bar
        anchors {
            top: true
            left: true
            right: true
        }
        margins {
            top: 5
            left: 610
            right: 610
        }
        implicitHeight: 26
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: "#cc060608"
            border.width: 1
            border.color: "#2e2e34"

            // Left: Workspaces + optional media (elided dynamically before center clock)
            Row {
                id: leftRow
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: clockLabel.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Row {
                    id: wsRow
                    spacing: 10
                    Repeater {
                        model: Hyprland.workspaces
                        Text {
                            required property var modelData
                            visible: modelData.id > 0
                            text: modelData.id
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 13
                            font.bold: modelData.active
                            color: modelData.active ? "#f6c177" : "#6e6a86"
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Hyprland.dispatch("workspace " + modelData.id)
                            }
                        }
                    }
                }

                Text {
                    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
                    visible: player !== null && (player.trackTitle || "").length > 0
                    width: Math.max(0, leftRow.width - wsRow.width - leftRow.spacing)
                    elide: Text.ElideRight
                    text: {
                        if (!player) return ""
                        const artist = player.trackArtist || ""
                        const title = player.trackTitle || ""
                        const full = artist.length > 0 ? artist + " - " + title : title
                        return "|  " + full
                    }
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: "#6e6a86"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (parent.player) parent.player.togglePlaying()
                        }
                    }
                }
            }

            // Center: Clock (exact center, same primary foreground color)
            Text {
                id: clockLabel
                anchors.centerIn: parent
                text: root.clockText
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                color: "#e0def4"
            }

            // Right: dynamic speaker & battery vector icons
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14

                Canvas {
                    id: volCanvas
                    width: 20
                    height: 14
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.fillStyle = "#e0def4"
                        ctx.strokeStyle = "#e0def4"
                        ctx.lineWidth = 1.4
                        ctx.lineCap = "round"

                        // Speaker body + cone
                        ctx.beginPath()
                        ctx.moveTo(1, 5)
                        ctx.lineTo(4, 5)
                        ctx.lineTo(8, 1.5)
                        ctx.lineTo(8, 12.5)
                        ctx.lineTo(4, 9)
                        ctx.lineTo(1, 9)
                        ctx.closePath()
                        ctx.fill()

                        if (root.volMuted || root.volLevel === 0) {
                            ctx.strokeStyle = "#6e6a86"
                            ctx.beginPath()
                            ctx.moveTo(11.5, 4.5)
                            ctx.lineTo(16.5, 9.5)
                            ctx.moveTo(16.5, 4.5)
                            ctx.lineTo(11.5, 9.5)
                            ctx.stroke()
                        } else {
                            if (root.volLevel >= 1) {
                                ctx.beginPath()
                                ctx.arc(8.5, 7, 3.2, -0.7, 0.7)
                                ctx.stroke()
                            }
                            if (root.volLevel > 33) {
                                ctx.beginPath()
                                ctx.arc(8.5, 7, 5.8, -0.75, 0.75)
                                ctx.stroke()
                            }
                            if (root.volLevel > 66) {
                                ctx.beginPath()
                                ctx.arc(8.5, 7, 8.4, -0.8, 0.8)
                                ctx.stroke()
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            actionProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
                            actionProc.running = true
                        }
                    }
                }

                Canvas {
                    id: batCanvas
                    width: 24
                    height: 12
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)

                        // Outer battery shell (always white)
                        ctx.strokeStyle = "#e0def4"
                        ctx.lineWidth = 1.2
                        ctx.strokeRect(0.6, 0.6, 19.8, 10.8)

                        // Battery positive terminal cap (always white)
                        ctx.fillStyle = "#e0def4"
                        ctx.fillRect(21.2, 3.5, 2, 5)

                        // Inner fill in 10% steps; red when <= 20%
                        const steps = Math.max(0, Math.min(10, Math.ceil(root.batLevel / 10)))
                        if (steps > 0) {
                            const maxW = 16.4
                            const fillW = maxW * (steps / 10.0)
                            ctx.fillStyle = (root.batLevel <= 20) ? "#eb6f92" : "#e0def4"
                            ctx.fillRect(2.3, 2.3, fillW, 7.4)
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.powerMenuOpen = !root.powerMenuOpen
                    }
                }
            }
        }
    }

    // Power Profile Card Popup
    PopupWindow {
        anchor.window: bar
        anchor.rect.x: bar.width - 240
        anchor.rect.y: bar.height + 6
        implicitWidth: 240
        implicitHeight: 74
        visible: root.powerMenuOpen
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: "#dd060608"
            border.width: 1
            border.color: "#2e2e34"

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                Repeater {
                    model: [
                        { id: "eco",         label: "eco          silent" },
                        { id: "performance", label: "performance  max" }
                    ]
                    Text {
                        required property var modelData
                        readonly property bool active: root.powerMode === modelData.id
                        text: (active ? "[*] " : "[ ] ") + modelData.label
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        color: active ? "#eae6df" : "#6e6a86"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                actionProc.command = [Quickshell.env("HOME") + "/dotfiles/bin/power-profile.sh", modelData.id]
                                actionProc.running = true
                                root.powerMode = modelData.id
                                root.powerMenuOpen = false
                            }
                        }
                    }
                }
            }
        }
    }
}
