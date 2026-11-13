import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root

    property string volText: "vol --"
    property string batText: "bat --"
    property string powerMode: "eco"
    property string clockText: Qt.formatDateTime(new Date(), "hh:mm")
    property bool powerMenuOpen: false
    property bool barVisible: false

    IpcHandler {
        target: "bar"
        function toggle(): void {
            root.barVisible = !root.barVisible
            if (!root.barVisible) root.powerMenuOpen = false
        }
    }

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
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{v=int($2*100+0.5); if ($3==\"[MUTED]\") printf \"vol mute\"; else printf \"vol %d\", v}'"]
        stdout: SplitParser {
            onRead: data => {
                const t = data.trim()
                if (t.length > 0) root.volText = t
            }
        }
    }

    Process {
        id: batProc
        command: ["sh", "-c", "cap=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1); [ -n \"$cap\" ] && printf 'bat %s' \"$cap\" || printf 'bat ac'"]
        stdout: SplitParser {
            onRead: data => {
                const t = data.trim()
                if (t.length > 0) root.batText = t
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
        visible: root.barVisible
        exclusionMode: ExclusionMode.Ignore
        anchors {
            top: true
            left: true
            right: true
        }
        margins {
            top: 7
            left: 610
            right: 610
        }
        implicitHeight: 32
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 14
            color: "#f5060608"
            border.width: 1
            border.color: "#2e2e34"

            // Left: Workspaces + optional media
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14

                Row {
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
                    text: {
                        if (!player) return ""
                        const artist = player.trackArtist || ""
                        const title = player.trackTitle || ""
                        const full = artist.length > 0 ? artist + " - " + title : title
                        return "|  " + (full.length > 36 ? full.slice(0, 33) + "..." : full)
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
                anchors.centerIn: parent
                text: root.clockText
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                color: "#e0def4"
            }

            // Right: vol / bat
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 16

                Text {
                    text: root.volText
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 13
                    color: "#e0def4"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            actionProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
                            actionProc.running = true
                        }
                    }
                }

                Text {
                    text: root.batText
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 13
                    color: root.powerMenuOpen ? "#f6c177" : "#e0def4"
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
            color: "#f7060608"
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
