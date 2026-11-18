import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root

    property int volLevel: 0
    property bool volMuted: false
    property bool volReady: false
    property int batLevel: 100
    property bool batCharging: false
    property string batPowerText: ""
    property string gpuStatusText: "sleep"
    property bool gpuActive: false
    property string powerMode: "eco"
    property string clockText: Qt.formatDateTime(new Date(), "hh:mm")
    property string fullClockText: Qt.formatDateTime(new Date(), "hh:mm:ss")
    property string fullDateText: Qt.formatDateTime(new Date(), "dd MMMM yyyy, dddd")
    property int calYear: (new Date()).getFullYear()
    property int calMonth: (new Date()).getMonth()
    property bool powerMenuOpen: false
    property bool clockMenuOpen: false
    property bool wifiMenuOpen: false
    property bool btMenuOpen: false
    property bool audioMenuOpen: false
    property var audioSinks: []
    property bool wifiEnabled: true
    property bool wifiConnected: false
    property string wifiSsid: ""
    property int wifiSignal: 0
    property bool wifiScanning: false
    property var wifiNetworks: []
    property string wifiPassSsid: ""
    property string wifiPassError: ""
    property bool wifiConnecting: false
    property bool wifiShowPass: false
    property string warpStatus: "off"
    property bool dndActive: false
    property bool dndReady: false
    property bool btEnabled: false
    property bool btDiscoverable: false
    property bool btPairable: false
    property bool btConnected: false
    property string btDeviceName: ""
    property bool btScanning: false
    property var btDevices: []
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

    function drawBell(ctx, active, showSlash) {
        const c = active ? "#f6c177" : "#6e6a86"
        ctx.strokeStyle = c
        ctx.fillStyle = c
        ctx.lineWidth = 1.4
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        // Bell dome & flare
        ctx.beginPath()
        ctx.moveTo(5.2, 6.2)
        ctx.arc(9, 6.2, 3.8, Math.PI, 0, false)
        ctx.lineTo(13.6, 10.2)
        ctx.lineTo(4.4, 10.2)
        ctx.closePath()
        ctx.stroke()
        // Clapper
        ctx.beginPath()
        ctx.arc(9, 11.6, 1.1, 0, Math.PI, false)
        ctx.stroke()
        if (showSlash) {
            ctx.beginPath()
            ctx.moveTo(3.2, 1.8)
            ctx.lineTo(14.8, 12.6)
            ctx.stroke()
        }
    }

    Timer {
        id: osdTimer
        interval: 1400
        repeat: false
        onTriggered: root.osdVisible = false
    }

    Timer {
        interval: (root.clockMenuOpen || root.wifiMenuOpen || root.btMenuOpen || root.powerMenuOpen) ? 1000 : 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const now = new Date()
            root.clockText = Qt.formatDateTime(now, "hh:mm")
            root.fullClockText = Qt.formatDateTime(now, "hh:mm:ss")
            root.fullDateText = Qt.formatDateTime(now, "dd MMMM yyyy, dddd")
            volProc.running = true
            batProc.running = true
            powerProc.running = true
            wifiProc.running = true
            btProc.running = true
            dndProc.running = true
            if (root.wifiMenuOpen) {
                wifiListProc.running = true
                warpProc.running = true
            }
            if (root.btMenuOpen) btListProc.running = true
            if (root.powerMenuOpen) powerStatsProc.running = true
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
        id: volSetProc
    }

    Process {
        id: audioListProc
        command: ["python3", "-c", "import subprocess, json\ndef_sink = ''\ntry:\n    def_sink = subprocess.run(['pactl', 'get-default-sink'], capture_output=True, text=True, timeout=2).stdout.strip()\nexcept Exception:\n    pass\nout = []\ntry:\n    res = subprocess.run(['pactl', '-f', 'json', 'list', 'sinks'], capture_output=True, text=True, timeout=2)\n    for s in json.loads(res.stdout):\n        name = s.get('name', '')\n        if not name:\n            continue\n        desc = s.get('description') or name\n        out.append({'name': name, 'desc': desc, 'active': (name == def_sink)})\nexcept Exception:\n    pass\nprint(json.dumps(out))\n"]
        stdout: SplitParser {
            onRead: data => {
                try {
                    root.audioSinks = JSON.parse(data.trim())
                } catch (e) {
                    root.audioSinks = []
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

    Process {
        id: powerStatsProc
        command: ["python3", "-c", "import glob, os, subprocess, time\ndef read_int(p):\n    try:\n        with open(p) as f:\n            return int(f.read().strip())\n    except Exception:\n        return None\ndef read_str(p):\n    try:\n        with open(p) as f:\n            return f.read().strip()\n    except Exception:\n        return ''\ndef read_ac_draw_w(gpu_stat):\n    e1 = read_int('/sys/class/powercap/intel-rapl:0/energy_uj')\n    t1 = time.monotonic()\n    time.sleep(0.2)\n    e2 = read_int('/sys/class/powercap/intel-rapl:0/energy_uj')\n    t2 = time.monotonic()\n    cpu_w = ((e2 - e1) / 1e6) / (t2 - t1) if (e1 is not None and e2 is not None and e2 >= e1 and t2 > t1) else None\n    gpu_w = 0.0\n    if gpu_stat == 'active':\n        try:\n            out = subprocess.check_output(['nvidia-smi', '--query-gpu=power.draw', '--format=csv,noheader,nounits'], text=True, timeout=1.0).strip()\n            gpu_w = float(out.splitlines()[0])\n        except Exception:\n            pass\n    return (cpu_w + gpu_w) if cpu_w is not None else (gpu_w if gpu_w > 0 else None)\ngpu_stat = read_str('/sys/bus/pci/devices/0000:01:00.0/power/runtime_status')\nbat_dirs = sorted(glob.glob('/sys/class/power_supply/BAT*'))\npower_str = 'Power (--): --'\nif bat_dirs:\n    b = bat_dirs[0]\n    status = read_str(os.path.join(b, 'status'))\n    p_now = read_int(os.path.join(b, 'power_now'))\n    c_now = read_int(os.path.join(b, 'current_now'))\n    v_now = read_int(os.path.join(b, 'voltage_now'))\n    e_now = read_int(os.path.join(b, 'energy_now'))\n    q_now = read_int(os.path.join(b, 'charge_now'))\n    watts = None\n    if p_now is not None and p_now > 0:\n        watts = p_now / 1e6\n    elif c_now is not None and v_now is not None and c_now > 0:\n        watts = (c_now / 1e6) * (v_now / 1e6)\n    if status == 'Discharging':\n        rem = ''\n        if watts and e_now:\n            hrs = (e_now / 1e6) / watts\n            h = int(hrs)\n            m = int(round((hrs - h) * 60))\n            if m == 60:\n                h += 1; m = 0\n            rem = f'{h}h {m:02d}m'\n        elif c_now and c_now > 0 and q_now:\n            hrs = q_now / c_now\n            h = int(hrs)\n            m = int(round((hrs - h) * 60))\n            if m == 60:\n                h += 1; m = 0\n            rem = f'{h}h {m:02d}m'\n        w_lbl = f'{watts:.1f}W' if watts else '--'\n        power_str = f'Power ({w_lbl}): {rem or \"Discharging\"}'\n    else:\n        draw_w = read_ac_draw_w(gpu_stat)\n        w_lbl = f'{draw_w:.1f}W' if draw_w is not None else '--'\n        st_lbl = 'AC (Full)' if status == 'Full' else (status or '--')\n        power_str = f'Power ({w_lbl}): {st_lbl}'\ngpu_act = '1' if gpu_stat == 'active' else '0'\ngpu_lbl = 'active' if gpu_stat == 'active' else (gpu_stat or 'sleep')\nif gpu_stat == 'suspended':\n    gpu_lbl = 'sleep'\nprint(f'{power_str}:::{gpu_lbl}:::{gpu_act}')\n"]
        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split(":::")
                if (parts.length >= 3) {
                    root.batPowerText = parts[0]
                    root.gpuStatusText = parts[1]
                    root.gpuActive = (parts[2] === "1")
                }
            }
        }
    }

    Process {
        id: wifiProc
        command: ["sh", "-c", "w=$(nmcli radio wifi 2>/dev/null || echo \"disabled\"); line=$(nmcli -t -f active,ssid,signal dev wifi list --rescan no 2>/dev/null | grep \"^yes:\" | head -n1); if [ -n \"$line\" ]; then ssid=$(echo \"$line\" | sed \"s/^yes://\" | sed \"s/:[0-9]*$//\"); sig=$(echo \"$line\" | awk -F: \"{print \\$NF}\"); else ssid=\"\"; sig=0; fi; printf \"%s:::%s:::%s\\n\" \"$w\" \"$ssid\" \"$sig\""]
        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split(":::")
                if (parts.length >= 3) {
                    root.wifiEnabled = (parts[0] === "enabled")
                    root.wifiSsid = parts[1] || ""
                    const s = parseInt(parts[2])
                    root.wifiSignal = !isNaN(s) ? s : 0
                    root.wifiConnected = (root.wifiEnabled && root.wifiSsid.length > 0)
                }
            }
        }
    }

    Process {
        id: wifiToggleProc
        onExited: (code, status) => {
            wifiProc.running = true
            wifiListProc.running = true
        }
    }

    Process {
        id: wifiRescanProc
        command: ["sh", "-c", "nmcli dev wifi list --rescan yes >/dev/null 2>&1"]
        onExited: (code, status) => {
            root.wifiScanning = false
            wifiProc.running = true
            wifiListProc.running = true
        }
    }

    Process {
        id: warpProc
        command: ["sh", "-c", "s=$(warp-cli status 2>/dev/null); if echo \"$s\" | grep -qi \"Status update: Connected\"; then echo on; elif echo \"$s\" | grep -qi \"Connecting\"; then echo connecting; else echo off; fi"]
        stdout: SplitParser {
            onRead: data => {
                root.warpStatus = data.trim() || "off"
            }
        }
    }

    Process {
        id: warpToggleProc
        onExited: (code, status) => {
            warpProc.running = true
        }
    }

    Process {
        id: dndProc
        command: ["sh", "-c", "makoctl mode 2>/dev/null | grep -qx 'do-not-disturb' && echo 1 || echo 0"]
        stdout: SplitParser {
            onRead: data => {
                const nextDnd = (data.trim() === "1")
                const changed = root.dndReady && (nextDnd !== root.dndActive)
                root.dndActive = nextDnd
                root.dndReady = true
                dndBarCanvas.requestPaint()
                if (changed) root.triggerOsd("dnd", nextDnd ? 1 : 0, false)
            }
        }
    }

    Process {
        id: dndToggleProc
        command: ["makoctl", "mode", "-t", "do-not-disturb"]
        onExited: (code, status) => {
            dndProc.running = true
        }
    }

    IpcHandler {
        target: "dnd"
        function sync(): void {
            dndProc.running = true
        }
    }

    Process {
        id: wifiListProc
        command: ["python3", "-c", "import subprocess, json\nsaved = set()\ntry:\n    sres = subprocess.run(['nmcli', '-t', '-f', 'NAME,TYPE', 'connection', 'show'], capture_output=True, text=True, timeout=2)\n    for sl in sres.stdout.strip().splitlines():\n        sp = sl.rsplit(':', 1)\n        if len(sp) == 2 and sp[1].strip() == '802-11-wireless':\n            saved.add(sp[0].replace('\\\\:', ':').strip())\nexcept Exception:\n    pass\ntry:\n    res = subprocess.run(['nmcli', '-t', '-f', 'in-use,ssid,signal,security', 'dev', 'wifi', 'list', '--rescan', 'no'], capture_output=True, text=True, timeout=4)\n    lines = res.stdout.strip().splitlines()\nexcept Exception:\n    lines = []\nnets = {}\nfor line in lines:\n    parts = line.split(':')\n    if len(parts) >= 4:\n        in_use = (parts[0].strip() == '*')\n        security = parts[-1].strip()\n        try:\n            signal = int(parts[-2].strip())\n        except ValueError:\n            signal = 0\n        ssid = ':'.join(parts[1:-2]).replace('\\\\:', ':').strip()\n        if not ssid:\n            continue\n        if ssid not in nets or in_use or signal > nets[ssid]['signal']:\n            nets[ssid] = {'active': in_use, 'ssid': ssid, 'signal': signal, 'security': security, 'secure': (len(security) > 0 and security != '--'), 'saved': (ssid in saved)}\nsorted_nets = sorted(nets.values(), key=lambda x: (not x['active'], -x['signal']))\nprint(json.dumps(sorted_nets))\n"]
        stdout: SplitParser {
            onRead: data => {
                try {
                    root.wifiNetworks = JSON.parse(data.trim())
                } catch (e) {
                    root.wifiNetworks = []
                }
                root.wifiScanning = false
            }
        }
    }

    Process {
        id: wifiConnectProc
        onExited: (code, status) => {
            root.wifiConnecting = false
            if (code === 0) {
                root.wifiPassSsid = ""
                root.wifiPassError = ""
                wifiPassInput.text = ""
                wifiProc.running = true
                wifiListProc.running = true
            } else {
                root.wifiPassError = "Connection failed"
            }
        }
    }

    Process {
        id: btProc
        command: ["sh", "-c", "s=$(bluetoothctl show 2>/dev/null); p=$(printf \"%s\" \"$s\" | grep -q \"Powered: yes\" && echo \"on\" || echo \"off\"); d=$(printf \"%s\" \"$s\" | grep -q \"Discoverable: yes\" && echo \"on\" || echo \"off\"); pa=$(printf \"%s\" \"$s\" | grep -q \"Pairable: yes\" && echo \"on\" || echo \"off\"); c=$(bluetoothctl devices Connected 2>/dev/null | grep '^Device ' | head -n1 | cut -d\" \" -f3-); printf \"%s:::%s:::%s:::%s\\n\" \"$p\" \"$d\" \"$pa\" \"$c\""]
        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split(":::")
                if (parts.length >= 4) {
                    root.btEnabled = (parts[0] === "on")
                    root.btDiscoverable = (parts[1] === "on")
                    root.btPairable = (parts[2] === "on")
                    root.btDeviceName = parts[3] || ""
                    root.btConnected = (root.btEnabled && root.btDeviceName.length > 0)
                }
            }
        }
    }

    Process {
        id: btToggleProc
        onExited: (code, status) => {
            btProc.running = true
            btListProc.running = true
        }
    }

    Process {
        id: btListProc
        command: ["python3", "-c", "import subprocess, json, re\nconn_macs = set()\ntry:\n    res_c = subprocess.run(['bluetoothctl', 'devices', 'Connected'], capture_output=True, text=True, timeout=2)\n    for line in res_c.stdout.strip().splitlines():\n        parts = line.split()\n        if len(parts) >= 2 and parts[0] == 'Device':\n            conn_macs.add(parts[1])\nexcept Exception:\n    pass\nmac_re = re.compile(r'^[0-9A-Fa-f]{2}([-:][0-9A-Fa-f]{2}){5}$')\ndevs = []\nseen_macs = set()\nseen_names = set()\ntry:\n    res_p = subprocess.run(['bluetoothctl', 'devices', 'Paired'], capture_output=True, text=True, timeout=2)\n    lines = [l for l in res_p.stdout.strip().splitlines() if l.startswith('Device')]\n    paired_only = bool(lines)\n    if not lines:\n        res_p = subprocess.run(['bluetoothctl', 'devices'], capture_output=True, text=True, timeout=2)\n        lines = [l for l in res_p.stdout.strip().splitlines() if l.startswith('Device')]\n    for line in lines:\n        parts = line.split()\n        if len(parts) >= 2 and parts[0] == 'Device':\n            mac = parts[1]\n            if mac == '00:00:00:00:00:00' or mac in seen_macs:\n                continue\n            name = ' '.join(parts[2:]).strip() if len(parts) > 2 else ''\n            if not paired_only:\n                if not name or mac_re.match(name):\n                    continue\n                if name.lower() in seen_names:\n                    continue\n                seen_names.add(name.lower())\n            elif not name:\n                name = mac\n            seen_macs.add(mac)\n            devs.append({'mac': mac, 'name': name, 'connected': (mac in conn_macs)})\nexcept Exception:\n    pass\ndevs.sort(key=lambda x: (not x['connected'], x['name'].lower()))\nprint(json.dumps(devs))\n"]
        stdout: SplitParser {
            onRead: data => {
                try {
                    root.btDevices = JSON.parse(data.trim())
                } catch (e) {
                    root.btDevices = []
                }
                root.btScanning = false
            }
        }
    }

    Process {
        id: actionProc
        onExited: (code, status) => {
            wifiProc.running = true
            wifiListProc.running = true
            btProc.running = true
            btListProc.running = true
            volProc.running = true
            if (root.audioMenuOpen) audioListProc.running = true
        }
    }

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

    // Event-driven CapsLock & NumLock OSD watcher
    Process {
        id: lockEvents
        running: true
        command: ["python3", "-u", Quickshell.env("HOME") + "/dotfiles/bin/lock-osd-watch.py"]
        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split(" ")
                if (parts.length >= 2 && (parts[0] === "caps" || parts[0] === "num")) {
                    root.triggerOsd(parts[0], parts[1] === "1" ? 1 : 0, false)
                }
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

            // Left: Workspaces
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
                        root.wifiMenuOpen = false
                        root.btMenuOpen = false
                        root.audioMenuOpen = false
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

            // Crossed bell next to clock when DND is active
            Canvas {
                id: dndBarCanvas
                visible: root.dndActive
                width: 18
                height: 14
                anchors.left: clockLabel.right
                anchors.leftMargin: 6
                anchors.verticalCenter: clockLabel.verticalCenter
                onVisibleChanged: if (visible) requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    root.drawBell(ctx, true, true)
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -3
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dndToggleProc.running = true
                }
            }

            // Right: dynamic WiFi, Bluetooth, speaker + volume% & vertical rounded battery + battery%
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14

                // WiFi Item
                Item {
                    width: wifiRow.width
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    Row {
                        id: wifiRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: {
                                if (!root.wifiEnabled) return "󰤮"
                                if (!root.wifiConnected) return "󰤩"
                                if (root.wifiSignal >= 75) return "󰤨"
                                if (root.wifiSignal >= 50) return "󰤥"
                                if (root.wifiSignal >= 25) return "󰤢"
                                return "󰤟"
                            }
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 13
                            color: root.wifiConnected ? "#e0def4" : "#6e6a86"
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.wifiConnected ? (root.wifiSignal + "%") : (root.wifiEnabled ? "--" : "off")
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: root.wifiConnected ? "#e0def4" : "#6e6a86"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.clockMenuOpen = false
                            root.powerMenuOpen = false
                            root.btMenuOpen = false
                            root.audioMenuOpen = false
                            root.wifiMenuOpen = !root.wifiMenuOpen
                            if (root.wifiMenuOpen) {
                                root.wifiScanning = true
                                wifiListProc.running = true
                                warpProc.running = true
                            }
                        }
                    }
                }

                // Bluetooth Item
                Item {
                    width: btRow.width
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    Row {
                        id: btRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: !root.btEnabled ? "󰂲" : (root.btConnected ? "󰂱" : "󰂯")
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 13
                            color: root.btConnected ? "#f6c177" : (root.btEnabled ? "#e0def4" : "#6e6a86")
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.btConnected
                            text: root.btDeviceName
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: "#e0def4"
                            elide: Text.ElideRight
                            width: Math.min(implicitWidth, 60)
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.clockMenuOpen = false
                            root.powerMenuOpen = false
                            root.wifiMenuOpen = false
                            root.audioMenuOpen = false
                            root.btMenuOpen = !root.btMenuOpen
                            if (root.btMenuOpen) {
                                root.btScanning = true
                                btListProc.running = true
                            }
                        }
                    }
                }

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
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                actionProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
                                actionProc.running = true
                                return
                            }
                            root.clockMenuOpen = false
                            root.powerMenuOpen = false
                            root.wifiMenuOpen = false
                            root.btMenuOpen = false
                            root.audioMenuOpen = !root.audioMenuOpen
                            if (root.audioMenuOpen) {
                                audioListProc.running = true
                                volProc.running = true
                            }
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
                            root.wifiMenuOpen = false
                            root.btMenuOpen = false
                            root.audioMenuOpen = false
                            root.powerMenuOpen = !root.powerMenuOpen
                            if (root.powerMenuOpen) powerStatsProc.running = true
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
        implicitHeight: powerCard.implicitHeight
        visible: root.powerMenuOpen
        color: "transparent"

        Rectangle {
            id: powerCard
            anchors.fill: parent
            radius: 12
            color: "#cc060608"
            border.width: 1
            border.color: "#2e2e34"
            implicitHeight: powerCol.implicitHeight + 20

            Column {
                id: powerCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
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

                Rectangle {
                    width: parent.width
                    height: 1
                    color: "#2e2e34"
                }

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.batPowerText || "Power (--): --"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    color: "#e0def4"
                }

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: "dGPU:  " + root.gpuStatusText
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    color: root.gpuActive ? "#f6c177" : "#6e6a86"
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

    // WiFi In-Bar Management Popup
    PopupWindow {
        id: wifiPopup
        anchor.window: bar
        anchor.rect.x: bar.width - 290
        anchor.rect.y: bar.height + 6
        implicitWidth: 290
        implicitHeight: wifiCard.implicitHeight
        visible: root.wifiMenuOpen
        color: "transparent"

        Rectangle {
            id: wifiCard
            anchors.fill: parent
            radius: 12
            color: "#cc060608"
            border.width: 1
            border.color: "#2e2e34"
            implicitHeight: wifiCol.implicitHeight + 20

            Column {
                id: wifiCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 8

                // Header: Power toggle & Rescan button
                Row {
                    width: parent.width

                    Text {
                        id: wifiPowerText
                        text: (root.wifiEnabled ? "[*] " : "[ ] ") + (root.wifiEnabled ? "WiFi Enabled" : "WiFi Disabled")
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        font.bold: true
                        color: root.wifiEnabled ? "#f6c177" : "#6e6a86"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                wifiToggleProc.command = ["nmcli", "radio", "wifi", root.wifiEnabled ? "off" : "on"]
                                wifiToggleProc.running = true
                                root.wifiEnabled = !root.wifiEnabled
                                if (!root.wifiEnabled) {
                                    root.wifiConnected = false
                                    root.wifiSsid = ""
                                    root.wifiNetworks = []
                                }
                            }
                        }
                    }

                    Item {
                        width: Math.max(10, parent.width - wifiPowerText.implicitWidth - wifiRescanBtn.width)
                        height: 1
                    }

                    Rectangle {
                        id: wifiRescanBtn
                        width: 22
                        height: 18
                        radius: 4
                        color: rescanMouse.containsMouse ? "#2e2e34" : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: "#e0def4"
                        }
                        MouseArea {
                            id: rescanMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.wifiScanning = true
                                wifiRescanProc.running = true
                            }
                        }
                    }
                }

                // Current connection status
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: {
                        if (!root.wifiEnabled) return "Status: Disabled"
                        if (root.wifiConnected) return "SSID: " + root.wifiSsid + " (" + root.wifiSignal + "%)"
                        return "Status: Disconnected"
                    }
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    color: root.wifiConnected ? "#e0def4" : "#6e6a86"
                }

                // Cloudflare WARP toggle
                Text {
                    width: parent.width
                    text: root.warpStatus === "on"
                          ? "[*] WARP: Connected"
                          : (root.warpStatus === "connecting" ? "[~] WARP: Connecting..." : "[ ] WARP: Off")
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    font.bold: true
                    color: root.warpStatus === "off" ? "#6e6a86" : "#f6c177"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const nextConnect = (root.warpStatus === "off")
                            warpToggleProc.command = ["warp-cli", nextConnect ? "connect" : "disconnect"]
                            warpToggleProc.running = true
                            root.warpStatus = nextConnect ? "connecting" : "off"
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: "#2e2e34"
                }

                // Networks section header
                Row {
                    width: parent.width
                    visible: root.wifiEnabled

                    Text {
                        text: "Available Networks"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        font.bold: true
                        color: "#6e6a86"
                    }

                    Item {
                        width: Math.max(10, parent.width - 170)
                        height: 1
                    }

                    Text {
                        visible: root.wifiScanning
                        text: "scanning..."
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        color: "#f6c177"
                    }
                }

                // List of nearby networks
                Column {
                    width: parent.width
                    spacing: 2
                    visible: root.wifiEnabled

                    Text {
                        visible: root.wifiNetworks.length === 0
                        width: parent.width
                        text: root.wifiScanning ? "Searching for Wi-Fi networks..." : "No networks found"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        color: "#6e6a86"
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: 6
                        bottomPadding: 6
                    }

                    Repeater {
                        model: root.wifiNetworks.slice(0, 7)
                        Rectangle {
                            id: netRow
                            required property var modelData
                            width: parent.width
                            height: 26
                            radius: 6
                            color: netMouse.containsMouse ? "#2e2e34" : "transparent"

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 6
                                anchors.right: rightRow.left
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: netRow.modelData.active ? "✓" : " "
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: "#f6c177"
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: netRow.modelData.ssid
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    font.bold: netRow.modelData.active
                                    color: netRow.modelData.active ? "#f6c177" : "#e0def4"
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, parent.width - 24)
                                }
                            }

                            Row {
                                id: rightRow
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: netRow.modelData.secure ? "󰌾" : ""
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    color: "#6e6a86"
                                }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: {
                                            const s = netRow.modelData.signal
                                            if (s >= 75) return "󰤨"
                                            if (s >= 50) return "󰤥"
                                            if (s >= 25) return "󰤢"
                                            return "󰤟"
                                        }
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: netRow.modelData.active ? "#f6c177" : "#e0def4"
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: netRow.modelData.signal + "%"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        color: netRow.modelData.active ? "#f6c177" : "#6e6a86"
                                    }
                                }
                            }

                            MouseArea {
                                id: netMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (netRow.modelData.secure && (!netRow.modelData.saved || mouse.button === Qt.RightButton)) {
                                        root.wifiPassSsid = netRow.modelData.ssid
                                        root.wifiPassError = ""
                                        wifiPassInput.text = ""
                                        wifiPassInput.forceActiveFocus()
                                    } else {
                                        root.wifiPassSsid = ""
                                        root.wifiPassError = ""
                                        actionProc.command = ["nmcli", "dev", "wifi", "connect", netRow.modelData.ssid]
                                        actionProc.running = true
                                    }
                                }
                            }
                        }
                    }
                }

                // Inline Wi-Fi password input
                Rectangle {
                    id: wifiPassBox
                    width: parent.width
                    visible: root.wifiEnabled && root.wifiPassSsid !== ""
                    implicitHeight: wifiPassCol.implicitHeight + 14
                    radius: 8
                    color: "#16161bcc"
                    border.width: 1
                    border.color: "#f6c177"

                    function submitPassword() {
                        if (root.wifiConnecting || wifiPassInput.text.length === 0) return
                        root.wifiConnecting = true
                        root.wifiPassError = ""
                        wifiConnectProc.command = ["nmcli", "dev", "wifi", "connect", root.wifiPassSsid, "password", wifiPassInput.text]
                        wifiConnectProc.running = true
                    }

                    Column {
                        id: wifiPassCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 7
                        spacing: 6

                        Row {
                            width: parent.width
                            Text {
                                width: parent.width - 18
                                elide: Text.ElideRight
                                text: "Password: " + root.wifiPassSsid
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: "#f6c177"
                            }
                            Text {
                                text: "×"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                color: "#6e6a86"
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.wifiPassSsid = ""
                                        root.wifiPassError = ""
                                        wifiPassInput.text = ""
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Rectangle {
                                width: parent.width - connectBtn.width - 6
                                height: 26
                                radius: 6
                                color: "#060608cc"
                                border.width: 1
                                border.color: wifiPassInput.activeFocus ? "#f6c177" : "#2e2e34"

                                TextInput {
                                    id: wifiPassInput
                                    anchors.left: parent.left
                                    anchors.leftMargin: 7
                                    anchors.right: eyeBtn.left
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: "#e0def4"
                                    selectionColor: "#f6c177"
                                    selectedTextColor: "#060608"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    echoMode: root.wifiShowPass ? TextInput.Normal : TextInput.Password
                                    selectByMouse: true
                                    clip: true
                                    Keys.onReturnPressed: wifiPassBox.submitPassword()
                                    Keys.onEnterPressed: wifiPassBox.submitPassword()
                                    Keys.onEscapePressed: {
                                        root.wifiPassSsid = ""
                                        root.wifiPassError = ""
                                        wifiPassInput.text = ""
                                    }
                                }

                                Text {
                                    id: eyeBtn
                                    anchors.right: parent.right
                                    anchors.rightMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.wifiShowPass ? "󰈉" : "󰈈"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                    color: "#6e6a86"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.wifiShowPass = !root.wifiShowPass
                                    }
                                }
                            }

                            Rectangle {
                                id: connectBtn
                                width: 58
                                height: 26
                                radius: 6
                                color: connectMouse.containsMouse ? "#f6c177" : "#2e2e34"

                                Text {
                                    anchors.centerIn: parent
                                    text: root.wifiConnecting ? "..." : "Join"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: connectMouse.containsMouse ? "#060608" : "#e0def4"
                                }

                                MouseArea {
                                    id: connectMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wifiPassBox.submitPassword()
                                }
                            }
                        }

                        Text {
                            visible: root.wifiPassError !== ""
                            text: root.wifiPassError
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            color: "#eb6f92"
                        }
                    }
                }
            }
        }
    }

    // Bluetooth In-Bar Management Popup
    PopupWindow {
        id: btPopup
        anchor.window: bar
        anchor.rect.x: bar.width - 290
        anchor.rect.y: bar.height + 6
        implicitWidth: 290
        implicitHeight: btCard.implicitHeight
        visible: root.btMenuOpen
        color: "transparent"

        Rectangle {
            id: btCard
            anchors.fill: parent
            radius: 12
            color: "#cc060608"
            border.width: 1
            border.color: "#2e2e34"
            implicitHeight: btCol.implicitHeight + 20

            Column {
                id: btCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 8

                // Header: Power toggle & Rescan button
                Row {
                    width: parent.width

                    Text {
                        id: btPowerText
                        text: (root.btEnabled ? "[*] " : "[ ] ") + (root.btEnabled ? "Bluetooth Enabled" : "Bluetooth Disabled")
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        font.bold: true
                        color: root.btEnabled ? "#f6c177" : "#6e6a86"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const nextState = !root.btEnabled
                                btToggleProc.command = nextState
                                    ? ["sh", "-c", "bluetoothctl power on && bluetoothctl pairable on"]
                                    : ["sh", "-c", "bluetoothctl discoverable off; bluetoothctl pairable off; bluetoothctl power off"]
                                btToggleProc.running = true
                                root.btEnabled = nextState
                                root.btDiscoverable = false
                                root.btPairable = nextState
                                if (!nextState) {
                                    root.btConnected = false
                                    root.btDeviceName = ""
                                    root.btDevices = []
                                }
                            }
                        }
                    }

                    Item {
                        width: Math.max(10, parent.width - btPowerText.implicitWidth - btRescanBtn.width)
                        height: 1
                    }

                    Rectangle {
                        id: btRescanBtn
                        width: 22
                        height: 18
                        radius: 4
                        color: btRescanMouse.containsMouse ? "#2e2e34" : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: "#e0def4"
                        }
                        MouseArea {
                            id: btRescanMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.btScanning = true
                                btListProc.running = true
                                btProc.running = true
                            }
                        }
                    }
                }

                // Current connection status
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: {
                        if (!root.btEnabled) return "Status: Disabled"
                        if (root.btConnected) return "Device: " + root.btDeviceName
                        return "Status: Disconnected"
                    }
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    color: root.btConnected ? "#e0def4" : "#6e6a86"
                }

                // Discoverable toggle (matches power menu style)
                Text {
                    visible: root.btEnabled
                    text: (root.btDiscoverable ? "[*] " : "[ ] ") + "Discoverable"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: root.btDiscoverable ? "#f6c177" : "#6e6a86"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const nextDisc = !root.btDiscoverable
                            btToggleProc.command = nextDisc
                                ? ["sh", "-c", "bluetoothctl pairable on && bluetoothctl discoverable on"]
                                : ["bluetoothctl", "discoverable", "off"]
                            btToggleProc.running = true
                            root.btDiscoverable = nextDisc
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: "#2e2e34"
                }

                // Devices section header
                Row {
                    width: parent.width
                    visible: root.btEnabled

                    Text {
                        text: "Paired Devices"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        font.bold: true
                        color: "#6e6a86"
                    }

                    Item {
                        width: Math.max(10, parent.width - 150)
                        height: 1
                    }

                    Text {
                        visible: root.btScanning
                        text: "refreshing..."
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        color: "#f6c177"
                    }
                }

                // List of devices
                Column {
                    width: parent.width
                    spacing: 4
                    visible: root.btEnabled

                    Text {
                        visible: root.btDevices.length === 0
                        width: parent.width
                        text: root.btScanning ? "Scanning devices..." : "No paired devices found"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        color: "#6e6a86"
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: 6
                        bottomPadding: 6
                    }

                    Repeater {
                        model: root.btDevices.slice(0, 6)
                        Rectangle {
                            id: devRow
                            required property var modelData
                            width: parent.width
                            height: 32
                            radius: 6
                            color: devMouse.containsMouse ? "#2e2e34" : "transparent"

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 6
                                anchors.right: devActionBtn.left
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: devRow.modelData.connected ? "󰂱" : "󰂯"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                    color: devRow.modelData.connected ? "#f6c177" : "#6e6a86"
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(0, parent.width - 24)
                                    spacing: 1

                                    Text {
                                        text: devRow.modelData.name
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: devRow.modelData.connected
                                        color: devRow.modelData.connected ? "#f6c177" : "#e0def4"
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }

                                    Text {
                                        text: devRow.modelData.mac
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        color: "#6e6a86"
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }
                                }
                            }

                            Rectangle {
                                id: devActionBtn
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                width: 74
                                height: 20
                                radius: 4
                                border.width: 1
                                border.color: devRow.modelData.connected ? "#eb6f92" : "#2e2e34"
                                color: devBtnMouse.containsMouse ? "#2e2e34" : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: devRow.modelData.connected ? "Disconnect" : "Connect"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    color: devRow.modelData.connected ? "#eb6f92" : "#f6c177"
                                }

                                MouseArea {
                                    id: devBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        actionProc.command = ["bluetoothctl", devRow.modelData.connected ? "disconnect" : "connect", devRow.modelData.mac]
                                        actionProc.running = true
                                    }
                                }
                            }

                            MouseArea {
                                id: devMouse
                                anchors.left: parent.left
                                anchors.right: devActionBtn.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    actionProc.command = ["bluetoothctl", devRow.modelData.connected ? "disconnect" : "connect", devRow.modelData.mac]
                                    actionProc.running = true
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Audio Output Selector Popup
    PopupWindow {
        id: audioPopup
        anchor.window: bar
        anchor.rect.x: bar.width - 280
        anchor.rect.y: bar.height + 6
        implicitWidth: 280
        implicitHeight: audioCard.implicitHeight
        visible: root.audioMenuOpen
        color: "transparent"

        Rectangle {
            id: audioCard
            anchors.fill: parent
            radius: 12
            color: "#cc060608"
            border.width: 1
            border.color: "#2e2e34"
            implicitHeight: audioCol.implicitHeight + 20

            Column {
                id: audioCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 8

                // Header: Mute toggle & volume percentage
                Row {
                    width: parent.width

                    Text {
                        id: audioMuteText
                        text: (root.volMuted ? "[*] " : "[ ] ") + (root.volMuted ? "Muted" : "Mute Audio")
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        font.bold: true
                        color: root.volMuted ? "#eb6f92" : "#e0def4"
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
                        width: Math.max(10, parent.width - audioMuteText.implicitWidth - audioVolText.implicitWidth)
                        height: 1
                    }

                    Text {
                        id: audioVolText
                        text: root.volLevel + "%"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        color: root.volMuted ? "#6e6a86" : "#f6c177"
                    }
                }

                // Volume slider bar
                Item {
                    id: audioSlider
                    width: parent.width
                    height: 16

                    function setVolFromX(xPos) {
                        const pct = Math.max(0, Math.min(100, Math.round((xPos / width) * 100)))
                        root.volLevel = pct
                        volCanvas.requestPaint()
                        if (!volSetProc.running) {
                            volSetProc.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", pct + "%"]
                            volSetProc.running = true
                        }
                    }

                    Rectangle {
                        id: sliderTrack
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 6
                        radius: 3
                        color: "#2e2e34"

                        Rectangle {
                            width: parent.width * (Math.max(0, Math.min(100, root.volLevel)) / 100.0)
                            height: parent.height
                            radius: 3
                            color: root.volMuted ? "#6e6a86" : "#f6c177"
                        }
                    }

                    Rectangle {
                        width: 10
                        height: 10
                        radius: 5
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, (parent.width * (Math.max(0, Math.min(100, root.volLevel)) / 100.0)) - width / 2))
                        color: "#e0def4"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressed: mouse => audioSlider.setVolFromX(mouse.x)
                        onPositionChanged: mouse => {
                            if (pressed) audioSlider.setVolFromX(mouse.x)
                        }
                        onReleased: mouse => {
                            const pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                            root.volLevel = pct
                            volCanvas.requestPaint()
                            volSetProc.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", pct + "%"]
                            volSetProc.running = true
                        }
                        onWheel: wheel => {
                            const delta = wheel.angleDelta.y > 0 ? 5 : -5
                            const pct = Math.max(0, Math.min(100, root.volLevel + delta))
                            root.volLevel = pct
                            volCanvas.requestPaint()
                            volSetProc.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", pct + "%"]
                            volSetProc.running = true
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: "#2e2e34"
                }

                Text {
                    text: "Output Devices"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    font.bold: true
                    color: "#6e6a86"
                }

                Column {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: root.audioSinks
                        Text {
                            required property var modelData
                            width: parent.width
                            elide: Text.ElideRight
                            text: (modelData.active ? "[*] " : "[ ] ") + modelData.desc
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: modelData.active ? "#f6c177" : (sinkMouse.containsMouse ? "#e0def4" : "#6e6a86")
                            MouseArea {
                                id: sinkMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    actionProc.command = ["pactl", "set-default-sink", modelData.name]
                                    actionProc.running = true
                                    root.audioMenuOpen = false
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Close popups when clicking outside or pressing Escape
    HyprlandFocusGrab {
        windows: [bar, powerPopup, clockPopup, wifiPopup, btPopup, audioPopup]
        active: root.powerMenuOpen || root.clockMenuOpen || root.wifiMenuOpen || root.btMenuOpen || root.audioMenuOpen
        onCleared: {
            root.powerMenuOpen = false
            root.clockMenuOpen = false
            root.wifiMenuOpen = false
            root.wifiPassSsid = ""
            root.wifiPassError = ""
            wifiPassInput.text = ""
            root.btMenuOpen = false
            root.audioMenuOpen = false
        }
    }

    // Volume, Brightness, CapsLock & NumLock OSD
    PanelWindow {
        id: osdWindow
        WlrLayershell.layer: WlrLayer.Overlay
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
                        } else if (root.osdKind === "caps") {
                            const c = root.osdValue === 1 ? "#f6c177" : "#6e6a86"
                            ctx.strokeStyle = c
                            ctx.lineWidth = 1.5
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"
                            ctx.beginPath()
                            ctx.moveTo(9, 1.5)
                            ctx.lineTo(14.5, 6.5)
                            ctx.lineTo(11.5, 6.5)
                            ctx.lineTo(11.5, 9.5)
                            ctx.lineTo(6.5, 9.5)
                            ctx.lineTo(6.5, 6.5)
                            ctx.lineTo(3.5, 6.5)
                            ctx.closePath()
                            ctx.stroke()
                            ctx.beginPath()
                            ctx.moveTo(5.5, 12.2)
                            ctx.lineTo(12.5, 12.2)
                            ctx.stroke()
                        } else if (root.osdKind === "num") {
                            const c = root.osdValue === 1 ? "#f6c177" : "#6e6a86"
                            ctx.strokeStyle = c
                            ctx.lineWidth = 1.5
                            ctx.lineCap = "round"
                            ctx.beginPath()
                            ctx.moveTo(6.5, 2)
                            ctx.lineTo(5.5, 12)
                            ctx.moveTo(12.5, 2)
                            ctx.lineTo(11.5, 12)
                            ctx.moveTo(3.5, 5)
                            ctx.lineTo(14.5, 5)
                            ctx.moveTo(3.5, 9)
                            ctx.lineTo(14.5, 9)
                            ctx.stroke()
                        } else if (root.osdKind === "dnd") {
                            root.drawBell(ctx, root.osdValue === 1, root.osdValue === 1)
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

                Item {
                    width: 130
                    height: 16
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        visible: root.osdKind === "vol" || root.osdKind === "bright"
                        width: parent.width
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
                        visible: root.osdKind === "caps" || root.osdKind === "num" || root.osdKind === "dnd"
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.osdKind === "caps" ? "Caps Lock" : (root.osdKind === "num" ? "Num Lock" : "DND")
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        color: "#e0def4"
                    }
                }

                Text {
                    width: 36
                    horizontalAlignment: Text.AlignRight
                    anchors.verticalCenter: parent.verticalCenter
                    text: (root.osdKind === "caps" || root.osdKind === "num" || root.osdKind === "dnd")
                          ? (root.osdValue === 1 ? "on" : "off")
                          : ((root.osdKind === "vol" && root.osdMuted) ? "mute" : root.osdValue + "%")
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: (root.osdKind === "caps" || root.osdKind === "num" || root.osdKind === "dnd")
                           ? (root.osdValue === 1 ? "#f6c177" : "#6e6a86")
                           : ((root.osdKind === "vol" && root.osdMuted) ? "#6e6a86" : "#e0def4")
                }
            }
        }
    }
}
