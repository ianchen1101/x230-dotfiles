pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common

// Claude: live spectrum under the track name in the dash media card.
// Its own cava (32 bands, 60 fps) feeds mirrored bars in an accent-to-tertiary gradient, with a
// glow that swells on the bass and a slow ripple while paused. Each band is scaled by its own recent
// maximum, so bass and treble bars swing as fully as the mids (user wanted bigger movement, no peak dots).
Item {
    id: root

    property bool active: false            // music playing and the card on screen
    property color accent: Theme.primary
    property color accent2: Theme.tertiary
    readonly property int bands: 32
    property var levels: new Array(bands).fill(0)
    property var bandMax: new Array(bands).fill(0.1)   // recent maximum per band, decays slowly
    property real bass: 0
    readonly property bool flowing: cava.running && active

    readonly property real gap: Math.max(2, Math.round(width / bands * 0.3))
    readonly property real barWidth: Math.max(2, (width - gap * (bands - 1)) / bands)
    readonly property real floorY: Math.round(height * 0.8)
    readonly property string confPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/dms-claude-spectrum.conf"

    // 1 = live bars, 0 = paused ripple; animated so the change of mode glides
    property real live: flowing ? 1 : 0
    Behavior on live {
        NumberAnimation {
            duration: 450
            easing.type: Easing.OutCubic
        }
    }
    property real phase: 0
    NumberAnimation on phase {
        from: 0
        to: Math.PI * 2
        duration: 2600
        loops: Animation.Infinite
        running: root.visible && root.live < 1
    }

    function feed(line) {
        const parts = line.split(";");
        if (parts.length < bands)
            return;
        const lv = new Array(bands);
        const mx = bandMax.slice();
        for (let i = 0; i < bands; i++) {
            const v = Math.min(1, Math.max(0, parseInt(parts[i], 10) / 1000 || 0));
            mx[i] = Math.max(v, mx[i] * 0.996, 0.05);     // floor keeps near-silent bands from amplifying noise
            const rel = v / mx[i];
            lv[i] = Math.min(1, Math.pow(0.3 * v + 0.7 * rel, 0.85));
        }
        bandMax = mx;
        levels = lv;
        bass = (lv[0] + lv[1] + lv[2] + lv[3]) / 4;
    }

    function settle() {
        levels = new Array(bands).fill(0);
        bass = 0;
    }

    // keep cava a while after the card closes: respawning it on every open can click on some hardware
    Timer {
        id: linger
        interval: 20000
    }
    onActiveChanged: if (!active)
        linger.restart()

    Process {
        id: cava

        running: root.active || linger.running
        environment: ({
                "PIPEWIRE_LATENCY": "2400/48000",
                "PULSE_LATENCY_MSEC": "50"
            })
        command: ["sh", "-c", `cat > '${root.confPath}' <<'CAVACONF'
[general]
framerate=60
bars=${root.bands}
autosens=1
lower_cutoff_freq=60
higher_cutoff_freq=12000
sleep_timer=0

[output]
method=raw
raw_target=/dev/stdout
data_format=ascii
ascii_max_range=1000
channels=mono
mono_option=average

[smoothing]
noise_reduction=25
monstercat=0
CAVACONF
command -v cava >/dev/null 2>&1 || exit 0
exec cava -p '${root.confPath}' < /dev/null`]

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                if (root.active)
                    root.feed(data);
            }
        }
        onRunningChanged: if (!running)
            root.settle()
    }

    // glow behind the bars, swelling with the bass
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.floorY - height * 0.62
        width: parent.width * (0.5 + 0.5 * root.bass * root.live)
        height: parent.height * 0.95
        radius: height / 2
        opacity: (0.08 + 0.3 * root.bass) * root.live + 0.05
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.35; color: root.accent }
            GradientStop { position: 0.65; color: root.accent2 }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Repeater {
        model: root.bands

        Item {
            id: band

            required property int index
            readonly property real t: index / (root.bands - 1)
            readonly property color tint: Qt.rgba(root.accent.r + (root.accent2.r - root.accent.r) * t, root.accent.g + (root.accent2.g - root.accent.g) * t, root.accent.b + (root.accent2.b - root.accent.b) * t, 1)
            readonly property real ripple: 0.2 + 0.16 * Math.sin(root.phase - index * 0.38)
            readonly property real level: root.live * (root.levels[index] ?? 0) + (1 - root.live) * ripple

            x: index * (root.barWidth + root.gap)
            width: root.barWidth
            height: root.height

            // bar, rising from the baseline
            Rectangle {
                width: parent.width
                height: Math.max(width, band.level * (root.floorY - 4))
                y: root.floorY - height
                radius: width / 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.lighter(band.tint, 1.1) }
                    GradientStop { position: 1.0; color: Qt.darker(band.tint, 1.6) }
                }
            }

            // reflection, fading downwards
            Rectangle {
                width: parent.width
                y: root.floorY + 2
                height: Math.max(width, band.level * (root.height - root.floorY - 2) * 0.85)
                radius: width / 2
                opacity: 0.3
                gradient: Gradient {
                    GradientStop { position: 0.0; color: band.tint }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }
    }
}
