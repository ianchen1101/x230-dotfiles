import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

// Top-bar pill: "EN" for English (keyboard-us), "注" for Zhuyin (chewing).
// Left click switches input method (same as Ctrl+Space), right click opens Fcitx settings.
// With Caps Lock on in English, a Caps Lock symbol slides in to the right of "EN" (user's wish,
// 2026-12-11); in Zhuyin only the keyboard light changes. The state comes from hyprland.lua, which
// writes 1/0 to $XDG_RUNTIME_DIR/claude-capslock whenever Caps Lock changes.
PluginComponent {
    id: root

    property string imName: "keyboard-us"
    readonly property bool zhuyin: imName.indexOf("chewing") !== -1
    readonly property string label: zhuyin ? "注" : "EN"

    property bool capsLock: false
    readonly property bool showCaps: capsLock && !zhuyin

    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000") + "/claude-capslock"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            // A write can be seen half done (empty file): only "1" or "0" count
            const v = text().trim();
            if (v === "1" || v === "0")
                root.capsLock = v === "1";
        }
    }

    // fcitx5 changes its tray icon whenever the input method changes,
    // so watching it updates the pill at once without polling.
    readonly property var fcitxItem: {
        const items = SystemTray.items.values;
        for (let i = 0; i < items.length; i++) {
            if (items[i] && items[i].id === "Fcitx")
                return items[i];
        }
        return null;
    }
    readonly property string fcitxIcon: fcitxItem ? String(fcitxItem.icon) : ""
    onFcitxIconChanged: refresh()

    function refresh() {
        if (!query.running)
            query.running = true;
    }

    Process {
        id: query
        command: ["fcitx5-remote", "-n"]
        stdout: SplitParser {
            onRead: data => {
                const name = data.trim();
                if (name.length > 0)
                    root.imName = name;
            }
        }
    }

    Process {
        id: toggle
        command: ["fcitx5-remote", "-t"]
        onExited: root.refresh()
    }

    // Safety net in case a change is missed (cheap: one tiny command every 2 s)
    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: refresh()

    pillClickAction: () => {
        if (!toggle.running)
            toggle.running = true;
    }
    pillRightClickAction: () => Quickshell.execDetached(["fcitx5-configtool"])

    // Caps Lock symbol: grows out of the right edge of "EN" with a little overshoot, in the accent colour
    component CapsMark: DIcon {
        property bool shown: false
        property real baseSize: 14
        name: "shift_lock"
        size: Math.round(baseSize * 1.15)
        color: Theme.primary
        filled: true
        opacity: shown ? 1 : 0
        scale: shown ? 1 : 0.3
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.shortDuration
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.mediumDuration
                easing.type: Easing.OutBack
                easing.overshoot: 2.2
            }
        }
    }

    horizontalBarPill: Component {
        Item {
            id: pill
            readonly property real labelWidth: Math.round(root.textSize * 1.9)
            readonly property real capsWidth: Math.round(root.textSize * 1.15)
            implicitWidth: labelWidth + (root.showCaps ? capsWidth : 0)
            implicitHeight: txt.implicitHeight
            Behavior on implicitWidth {
                NumberAnimation {
                    duration: Theme.mediumDuration
                    easing.type: Easing.OutCubic
                }
            }
            StyledText {
                id: txt
                x: Math.round((pill.labelWidth - width) / 2)
                anchors.verticalCenter: parent.verticalCenter
                text: root.label
                font.pixelSize: root.textSize
                font.weight: Font.DemiBold
                color: Theme.widgetTextColor
            }
            CapsMark {
                shown: root.showCaps
                baseSize: root.textSize
                x: pill.labelWidth - Math.round(root.textSize * 0.2)
                anchors.verticalCenter: parent.verticalCenter
                transformOrigin: Item.Left
            }
        }
    }

    verticalBarPill: Component {
        Item {
            id: vpill
            readonly property real labelHeight: Math.round(root.textSize * 1.6)
            implicitWidth: txt.implicitWidth
            implicitHeight: labelHeight + (root.showCaps ? Math.round(root.textSize * 1.2) : 0)
            Behavior on implicitHeight {
                NumberAnimation {
                    duration: Theme.mediumDuration
                    easing.type: Easing.OutCubic
                }
            }
            StyledText {
                id: txt
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round((vpill.labelHeight - height) / 2)
                text: root.label
                font.pixelSize: root.textSize
                font.weight: Font.DemiBold
                color: Theme.widgetTextColor
            }
            CapsMark {
                shown: root.showCaps
                baseSize: root.textSize
                anchors.horizontalCenter: parent.horizontalCenter
                y: vpill.labelHeight - Math.round(root.textSize * 0.15)
                transformOrigin: Item.Top
            }
        }
    }
}
