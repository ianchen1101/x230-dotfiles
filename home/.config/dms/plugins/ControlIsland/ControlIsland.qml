import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

// Top-right island: Wi-Fi + sound + power in one pill.
// Click Wi-Fi / sound -> control center, click power -> power menu (Suspend / Reboot / Power off).
// Scroll -> volume in 2% steps (same as the volume keys), right click on the speaker -> mute.
PluginComponent {
    id: root

    property bool lastPressOnPower: false
    property real volumeAccumulator: 0

    function networkIconName() {
        if (NetworkService.wifiToggling)
            return "sync";
        switch (NetworkService.networkStatus) {
        case "ethernet":
            return "lan";
        case "cellular":
            return "network_cell";
        case "vpn":
            return NetworkService.ethernetConnected ? "lan" : (NetworkService.cellularConnected ? "network_cell" : NetworkService.wifiSignalIcon);
        default:
            return NetworkService.wifiSignalIcon;
        }
    }

    function networkIconColor() {
        if (NetworkService.wifiToggling)
            return Theme.primary;
        if (NetworkService.isConnecting && !NetworkService.ethernetConnected)
            return Theme.primary;
        return NetworkService.networkStatus !== "disconnected" ? Theme.primary : Theme.surfaceText;
    }

    function audioIconColor() {
        return AudioService.sinkSilent ? Theme.widgetInactiveIconColor : Theme.widgetIconColor;
    }

    function changeVolume(delta) {
        if (!AudioService.sink?.audio)
            return;
        const step = SettingsData.audioWheelScrollAmount || 2;
        const isMouseWheel = Math.abs(delta) >= 120 && (Math.abs(delta) % 120) === 0;
        if (!isMouseWheel) {
            volumeAccumulator += delta;
            if (Math.abs(volumeAccumulator) < 100)
                return;
            delta = volumeAccumulator;
            volumeAccumulator = 0;
        }
        const maxVol = AudioService.sinkMaxVolume;
        const current = Math.round(AudioService.sink.audio.volume * 100);
        const next = delta > 0 ? Math.min(maxVol, current + step) : Math.max(0, current - step);
        AudioService.sink.audio.muted = false;
        AudioService.sink.audio.volume = next / 100;
    }

    // The pill reports where it was pressed just before it reports the click,
    // so the click can go to the part (power or not) that was pressed.
    pillClickAction: () => {
        Quickshell.execDetached(["dms", "ipc", "call", root.lastPressOnPower ? "powermenu" : "control-center", "toggle"]);
    }

    horizontalBarPill: Component {
        Row {
            id: row
            spacing: Theme.spacingXS + 2

            // the BasePill this content is shown in (it owns the mouse area)
            readonly property var pill: {
                let p = row.parent;
                while (p && !(typeof p.pressedAt === "function" && typeof p.handlePress === "function"))
                    p = p.parent;
                return p;
            }

            Connections {
                target: row.pill
                ignoreUnknownSignals: true
                function onPressedAt(x, y) {
                    const pt = row.pill.mapToItem(powerIcon, x, y);
                    root.lastPressOnPower = pt.x >= -row.spacing / 2;
                }
                function onRightClicked(x, y) {
                    const pt = row.pill.mapToItem(audioIcon, x, y);
                    if (pt.x >= -row.spacing / 2 && pt.x <= audioIcon.width + row.spacing / 2)
                        AudioService.toggleMute();
                }
                function onWheel(wheelEvent) {
                    root.changeVolume(wheelEvent.angleDelta.y);
                    wheelEvent.accepted = true;
                }
            }

            DIcon {
                id: netIcon
                anchors.verticalCenter: parent.verticalCenter
                name: root.networkIconName()
                size: root.iconSize
                color: root.networkIconColor()
            }
            DIcon {
                id: audioIcon
                anchors.verticalCenter: parent.verticalCenter
                name: AudioService.volumeIconName(AudioService.sink)
                size: root.iconSize
                color: root.audioIconColor()
            }
            DIcon {
                id: powerIcon
                anchors.verticalCenter: parent.verticalCenter
                name: "power_settings_new"
                size: root.iconSize
                color: Theme.widgetIconColor
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXS
            DIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: root.networkIconName()
                size: root.iconSize
                color: root.networkIconColor()
            }
            DIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: AudioService.volumeIconName(AudioService.sink)
                size: root.iconSize
                color: root.audioIconColor()
            }
            DIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "power_settings_new"
                size: root.iconSize
                color: Theme.widgetIconColor
            }
        }
    }
}
