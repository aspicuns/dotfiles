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
    property bool volReady: false
    property int batLevel: 100
    property bool batCharging: false
    property string powerMode: "eco"
    property string clockText: Qt.formatDateTime(new Date(), "hh:mm")
    property string fullClockText: Qt.formatDateTime(new Date(), "hh:mm:ss")
    property string fullDateText: Qt.formatDateTime(new Date(), "dd MMMM yyyy, dddd")
    property int calYear: (new Date()).getFullYear()
    property int calMonth: (new Date()).getMonth()
    property bool powerMenuOpen: false
    property bool clockMenuOpen: false
    property bool osdVisible: false
    property string osdKind: "vol"
    property int osdValue: 0
    property bool osdMuted: false

    function triggerOsd(kind, val, muted) {
        root.osdKind = kind
        root.osdValue = val
        root.osdMuted = muted
        root.osdVisible = true
        osdTimer.restart()
        osdIconCanvas.requestPaint()
    }

    function drawSpeaker(ctx, level, muted) {
        ctx.fillStyle = "#e0def4"
        ctx.strokeStyle = "#e0def4"
        ctx.lineWidth = 1.4
        ctx.lineCap = "round"

        ctx.beginPath()
        ctx.moveTo(1, 5)
        ctx.lineTo(4, 5)
        ctx.lineTo(8, 1.5)
        ctx.lineTo(8, 12.5)
        ctx.lineTo(4, 9)
        ctx.lineTo(1, 9)
        ctx.closePath()
        ctx.fill()

        if (muted || level === 0) {
            ctx.strokeStyle = "#6e6a86"
            ctx.beginPath()
            ctx.moveTo(11, 4.5)
            ctx.lineTo(16, 9.5)
            ctx.moveTo(16, 4.5)
            ctx.lineTo(11, 9.5)
            ctx.stroke()
        } else {
            if (level >= 1) {
                ctx.beginPath()
                ctx.arc(8.5, 7, 3.0, -0.7, 0.7)
                ctx.stroke()
            }
            if (level > 33) {
                ctx.beginPath()
                ctx.arc(8.5, 7, 5.5, -0.75, 0.75)
                ctx.stroke()
            }
            if (level > 66) {
                ctx.beginPath()
                ctx.arc(8.5, 7, 8.0, -0.8, 0.8)
                ctx.stroke()
            }
        }
    }

    Timer {
        id: osdTimer
        interval: 1400
        repeat: false
        onTriggered: root.osdVisible = false
    }

    Timer {
        interval: root.clockMenuOpen ? 1000 : 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const now = new Date()
            clockText = Qt.formatDateTime(now, "hh:mm")
            fullClockText = Qt.formatDateTime(now, "hh:mm:ss")
            fullDateText = Qt.formatDateTime(now, "dd MMMM yyyy, dddd")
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
                    const nextVol = !isNaN(v) ? v : root.volLevel
                    const changed = root.volReady && (nextVol !== root.volLevel || m !== root.volMuted)
                    root.volLevel = nextVol
                    root.volMuted = m
                    root.volReady = true
                    volCanvas.requestPaint()
                    if (changed) root.triggerOsd("vol", root.volLevel, root.volMuted)
                }
            }
        }
    }

    Process {
        id: batProc
        command: ["sh", "-c", "printf '%s %s %s\\n' \"$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1)\" \"$(cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -n1)\" \"$(cat /sys/class/power_supply/AC*/online /sys/class/power_supply/ADP*/online 2>/dev/null | head -n1)\""]
        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split(" ")
                const b = parseInt(parts[0])
                if (!isNaN(b)) root.batLevel = b
                const st = parts.length >= 2 ? parts[1] : ""
                const ac = parts.length >= 3 ? parts[2] === "1" : false
                root.batCharging = (st === "Charging" || ac)
                batCanvas.requestPaint()
                boltCanvas.requestPaint()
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

    Process {
        id: brightProc
        command: ["sh", "-c", "brightnessctl -m | awk -F, '{gsub(/%/, \"\", $4); print $4}'"]
        stdout: SplitParser {
            onRead: data => {
                const b = parseInt(data.trim())
                if (!isNaN(b)) root.triggerOsd("bright", b, false)
            }
        }
    }

    IpcHandler {
        target: "osd"
        function brightness(): void {
            brightProc.running = true
        }
    }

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
                    spacing: 2
                    Repeater {
                        model: Hyprland.workspaces
                        Item {
                            required property var modelData
                            visible: modelData.id > 0
                            width: Math.max(18, wsText.implicitWidth + 10)
                            height: 24

                            Text {
                                id: wsText
                                anchors.centerIn: parent
                                text: modelData.id
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                                font.bold: modelData.active
                                color: modelData.active ? "#f6c177" : "#6e6a86"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.activate()
                            }
                        }
                    }
                }

                Text {
                    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
                    visible: player !== null && (player.trackTitle || "").length > 0
                    width: Math.max(0, leftRow.width - wsRow.width - leftRow.spacing)
                    height: 24
                    verticalAlignment: Text.AlignVCenter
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
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.powerMenuOpen = false
                        if (!root.clockMenuOpen) {
                            const now = new Date()
                            root.calYear = now.getFullYear()
                            root.calMonth = now.getMonth()
                            root.fullClockText = Qt.formatDateTime(now, "hh:mm:ss")
                            root.fullDateText = Qt.formatDateTime(now, "dd MMMM yyyy, dddd")
                        }
                        root.clockMenuOpen = !root.clockMenuOpen
                    }
                }
            }

            // Right: dynamic speaker + volume% & vertical rounded battery + battery%
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14

                Item {
                    width: volRow.width
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    Row {
                        id: volRow
                        anchors.centerIn: parent
                        spacing: 6

                        Canvas {
                            id: volCanvas
                            width: 18
                            height: 14
                            anchors.verticalCenter: parent.verticalCenter
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                root.drawSpeaker(ctx, root.volLevel, root.volMuted)
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.volLevel + "%"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: root.volMuted ? "#6e6a86" : "#e0def4"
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

                Item {
                    width: batRow.width
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    Row {
                        id: batRow
                        anchors.centerIn: parent
                        spacing: 5

                        Canvas {
                            id: batCanvas
                            width: 13
                            height: 16
                            anchors.verticalCenter: parent.verticalCenter
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)

                                function roundRect(x, y, w, h, r) {
                                    const rad = Math.min(r, w / 2, h / 2)
                                    ctx.beginPath()
                                    ctx.moveTo(x + rad, y)
                                    ctx.arcTo(x + w, y, x + w, y + h, rad)
                                    ctx.arcTo(x + w, y + h, x, y + h, rad)
                                    ctx.arcTo(x, y + h, x, y, rad)
                                    ctx.arcTo(x, y, x + w, y, rad)
                                    ctx.closePath()
                                }

                                // Top positive terminal cap (always white)
                                ctx.fillStyle = "#e0def4"
                                roundRect(4.5, 0.4, 4, 1.8, 0.7)
                                ctx.fill()

                                // Vertical rounded outer shell (always white)
                                ctx.strokeStyle = "#e0def4"
                                ctx.lineWidth = 1.2
                                roundRect(1.2, 2.8, 10.6, 12.4, 2.4)
                                ctx.stroke()

                                // Inner fill bottom-up in 10% steps with generous inner padding; red when <= 20%
                                const steps = Math.max(0, Math.min(10, Math.ceil(root.batLevel / 10)))
                                if (steps > 0) {
                                    const ix = 3.4
                                    const iy = 5.0
                                    const iw = 6.2
                                    const maxH = 8.0
                                    const fillH = maxH * (steps / 10.0)
                                    const fillY = iy + (maxH - fillH)
                                    ctx.fillStyle = (root.batLevel <= 20) ? "#eb6f92" : "#e0def4"
                                    roundRect(ix, fillY, iw, fillH, 1.0)
                                    ctx.fill()
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.batLevel + "%"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: "#e0def4"
                        }

                        Canvas {
                            id: boltCanvas
                            visible: root.batCharging
                            width: 8
                            height: 12
                            anchors.verticalCenter: parent.verticalCenter
                            onVisibleChanged: if (visible) requestPaint()
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.fillStyle = "#e0def4"
                                ctx.beginPath()
                                ctx.moveTo(5.0, 0.5)
                                ctx.lineTo(1.0, 6.8)
                                ctx.lineTo(4.0, 6.8)
                                ctx.lineTo(3.0, 11.5)
                                ctx.lineTo(7.2, 5.2)
                                ctx.lineTo(4.2, 5.2)
                                ctx.closePath()
                                ctx.fill()
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.clockMenuOpen = false
                            root.powerMenuOpen = !root.powerMenuOpen
                        }
                    }
                }
            }
        }
    }

    // Power Profile Card Popup
    PopupWindow {
        id: powerPopup
        anchor.window: bar
        anchor.rect.x: bar.width - 240
        anchor.rect.y: bar.height + 6
        implicitWidth: 240
        implicitHeight: 74
        visible: root.powerMenuOpen
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: "#cc060608"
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
                        color: active ? "#f6c177" : "#6e6a86"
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

    // Clock & Calendar Popup
    PopupWindow {
        id: clockPopup
        anchor.window: bar
        anchor.rect.x: Math.round((bar.width - 252) / 2)
        anchor.rect.y: bar.height + 6
        implicitWidth: 252
        implicitHeight: 248
        visible: root.clockMenuOpen
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: "#cc060608"
            border.width: 1
            border.color: "#2e2e34"

            Column {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.fullClockText
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 22
                    font.bold: true
                    color: "#e0def4"
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.fullDateText
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    color: "#6e6a86"
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: "#2e2e34"
                }

                Item {
                    width: parent.width
                    height: 20

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "<"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                        color: "#e0def4"
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.calMonth === 0) {
                                    root.calMonth = 11
                                    root.calYear -= 1
                                } else {
                                    root.calMonth -= 1
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: {
                            const months = ["January", "February", "March", "April", "May", "June",
                                            "July", "August", "September", "October", "November", "December"]
                            return months[root.calMonth] + " " + root.calYear
                        }
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        font.bold: true
                        color: "#e0def4"
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: ">"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                        color: "#e0def4"
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.calMonth === 11) {
                                    root.calMonth = 0
                                    root.calYear += 1
                                } else {
                                    root.calMonth += 1
                                }
                            }
                        }
                    }
                }

                Grid {
                    width: parent.width
                    columns: 7
                    rowSpacing: 3
                    columnSpacing: 0

                    Repeater {
                        model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                        Text {
                            required property string modelData
                            width: 32
                            height: 18
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: modelData
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            color: "#6e6a86"
                        }
                    }

                    Repeater {
                        model: {
                            const firstDay = new Date(root.calYear, root.calMonth, 1).getDay()
                            const startOffset = (firstDay + 6) % 7 // Monday-first
                            const daysInMonth = new Date(root.calYear, root.calMonth + 1, 0).getDate()
                            const now = new Date()
                            const isCurMonth = (now.getFullYear() === root.calYear && now.getMonth() === root.calMonth)
                            const today = now.getDate()
                            const cells = []
                            for (let i = 0; i < startOffset; i++) cells.push({ day: "", isToday: false })
                            for (let d = 1; d <= daysInMonth; d++) cells.push({ day: String(d), isToday: isCurMonth && d === today })
                            return cells
                        }
                        Rectangle {
                            required property var modelData
                            width: 32
                            height: 20
                            radius: 5
                            color: modelData.isToday ? "#f6c177" : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: modelData.day
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.bold: modelData.isToday
                                color: modelData.isToday ? "#060608" : "#e0def4"
                            }
                        }
                    }
                }
            }
        }
    }

    // Close popups when clicking outside or pressing Escape
    HyprlandFocusGrab {
        windows: [bar, powerPopup, clockPopup]
        active: root.powerMenuOpen || root.clockMenuOpen
        onCleared: {
            root.powerMenuOpen = false
            root.clockMenuOpen = false
        }
    }

    // Volume & Brightness OSD
    PanelWindow {
        id: osdWindow
        anchors {
            bottom: true
        }
        margins {
            bottom: 68
        }
        implicitWidth: 232
        implicitHeight: 40
        exclusionMode: ExclusionMode.Ignore
        visible: root.osdVisible
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: "#e6060608"
            border.width: 1
            border.color: "#2e2e34"

            Row {
                anchors.centerIn: parent
                spacing: 10

                Canvas {
                    id: osdIconCanvas
                    width: 18
                    height: 14
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        if (root.osdKind === "vol") {
                            root.drawSpeaker(ctx, root.osdValue, root.osdMuted)
                        } else {
                            const cx = 9
                            const cy = 7
                            ctx.strokeStyle = "#e0def4"
                            ctx.fillStyle = "#e0def4"
                            ctx.lineWidth = 1.4
                            ctx.lineCap = "round"
                            ctx.beginPath()
                            ctx.arc(cx, cy, 2.7, 0, Math.PI * 2)
                            ctx.fill()
                            for (let i = 0; i < 8; i++) {
                                const a = i * Math.PI / 4
                                ctx.beginPath()
                                ctx.moveTo(cx + Math.cos(a) * 4.5, cy + Math.sin(a) * 4.5)
                                ctx.lineTo(cx + Math.cos(a) * 6.3, cy + Math.sin(a) * 6.3)
                                ctx.stroke()
                            }
                        }
                    }
                }

                Rectangle {
                    width: 130
                    height: 5
                    radius: 2.5
                    color: "#2e2e34"
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(100, root.osdValue)) / 100
                        height: parent.height
                        radius: parent.radius
                        color: (root.osdKind === "vol" && root.osdMuted) ? "#6e6a86" : "#f6c177"
                    }
                }

                Text {
                    width: 36
                    horizontalAlignment: Text.AlignRight
                    anchors.verticalCenter: parent.verticalCenter
                    text: (root.osdKind === "vol" && root.osdMuted) ? "mute" : root.osdValue + "%"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: (root.osdKind === "vol" && root.osdMuted) ? "#6e6a86" : "#e0def4"
                }
            }
        }
    }
}
