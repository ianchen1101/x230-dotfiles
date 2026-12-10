import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

// Top-bar pill: "EN" for English (keyboard-us), "注" for Zhuyin (chewing).
// Left click switches input method (same as Ctrl+Space), right click opens Fcitx settings.
PluginComponent {
    id: root

    property string imName: "keyboard-us"
    readonly property bool zhuyin: imName.indexOf("chewing") !== -1
    readonly property string label: zhuyin ? "注" : "EN"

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

    horizontalBarPill: Component {
        Item {
            implicitWidth: Math.round(root.textSize * 1.9)
            implicitHeight: txt.implicitHeight
            StyledText {
                id: txt
                anchors.centerIn: parent
                text: root.label
                font.pixelSize: root.textSize
                font.weight: Font.DemiBold
                color: Theme.widgetTextColor
            }
        }
    }

    verticalBarPill: Component {
        Item {
            implicitWidth: txt.implicitWidth
            implicitHeight: Math.round(root.textSize * 1.6)
            StyledText {
                id: txt
                anchors.centerIn: parent
                text: root.label
                font.pixelSize: root.textSize
                font.weight: Font.DemiBold
                color: Theme.widgetTextColor
            }
        }
    }
}
