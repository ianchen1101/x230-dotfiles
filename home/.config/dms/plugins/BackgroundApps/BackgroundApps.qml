import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

// Top-right island "背景應用程式": the Windows "^" for this bar (user's wish, 2026-12-17).
// Its popup lists the apps that are still running with every window closed (QQ Music keeps playing
// after its window is closed, but its Linux version has no tray icon). ~/.local/bin/claude-background-apps
// works them out the way Windows Task Manager splits "Apps" from "Background processes" (see its header)
// and prints them as JSON lines; a small dot on the arrow means there is at least one.
// Click = open its window again (launches the app; a running app shows its window), 結束 = quit it
// (systemctl --user stop on its units), right click = the same two as a menu.
// It replaces dms's own tray island (systemTray). Tray icons are not listed (user's wish, 2026-12-17:
// no 系統匣圖示 section); an app with a tray icon is listed like any other once its windows are closed.
PluginComponent {
    id: root

    // [ids] and {id: {id, name, units, memoryMB}} from the helper; the list only changes when an app
    // comes or goes, so the rows are not rebuilt (and lose hover) when only the memory changes
    property var appIds: []
    property var appInfo: ({})
    // apps just told to quit, hidden until the helper confirms they are gone
    property var endingIds: ({})
    // the popup shows an app's menu (open / quit) in place of the list: the app's id, or ""
    property string menuFor: ""

    // the rows: background apps minus those quitting; reassigned
    // only when the list itself changes
    property var shownAppIds: []

    onAppIdsChanged: refreshShown()
    onAppInfoChanged: refreshShown()
    onEndingIdsChanged: refreshShown()

    function refreshShown() {
        const ids = appIds.filter(id => !endingIds[id] && appInfo[id]);
        if (ids.join("\n") !== shownAppIds.join("\n"))
            shownAppIds = ids;
    }

    function appEntry(id) {
        return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id);
    }

    function appIcon(id) {
        return Paths.getAppIcon(id, appEntry(id));
    }

    function appSubtitle(id) {
        const mb = appInfo[id]?.memoryMB || 0;
        return "正在背景執行" + (mb > 0 ? `・記憶體 ${mb} MB` : "");
    }

    function openApp(id) {
        const entry = appEntry(id);
        if (entry)
            SessionService.launchDesktopEntry(entry);
    }

    function endApp(id) {
        const units = appInfo[id]?.units || [];
        if (!units.length)
            return;
        const ending = Object.assign({}, endingIds);
        ending[id] = true;
        endingIds = ending;
        Quickshell.execDetached(["systemctl", "--user", "stop"].concat(units));
        endingReset.restart();
    }

    function takeHelperLine(line) {
        let apps;
        try {
            apps = JSON.parse(line).apps || [];
        } catch (e) {
            return;
        }
        const info = {};
        for (const app of apps)
            info[app.id] = app;
        appInfo = info;
        const ids = apps.map(a => a.id);
        if (ids.join("\n") !== appIds.join("\n"))
            appIds = ids;
    }

    Timer {
        id: endingReset
        interval: 8000
        onTriggered: root.endingIds = ({})
    }

    Process {
        id: helper
        command: [Quickshell.env("HOME") + "/.local/bin/claude-background-apps"]
        running: true
        stdout: SplitParser {
            onRead: line => root.takeHelperLine(line)
        }
        onExited: helperRestart.start()
    }

    Timer {
        id: helperRestart
        interval: 5000
        onTriggered: helper.running = true
    }

    // ---- the island: one arrow, turned up while the popup is open ----
    component Arrow: Item {
        id: arrow

        property int iconSize: 16
        property bool open: false
        property bool dot: false

        implicitWidth: iconSize
        implicitHeight: iconSize
        width: implicitWidth
        height: implicitHeight

        DIcon {
            anchors.centerIn: parent
            name: "expand_more"
            size: arrow.iconSize
            color: Theme.widgetIconColor
            rotation: arrow.open ? 180 : 0
            Behavior on rotation {
                NumberAnimation {
                    duration: Theme.shortDuration
                    easing.type: Theme.standardEasing
                }
            }
        }

        // some app runs with its window closed
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: -3
            anchors.topMargin: -1
            width: 6
            height: 6
            radius: 3
            color: Theme.primary
            opacity: arrow.dot ? 1 : 0
            scale: arrow.dot ? 1 : 0.2
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.shortDuration
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: Theme.shortDuration
                    easing.type: Easing.OutBack
                }
            }
        }
    }

    horizontalBarPill: Component {
        Arrow {
            iconSize: root.iconSize
            open: root.interactionActive
            dot: root.shownAppIds.length > 0
        }
    }

    verticalBarPill: Component {
        Arrow {
            iconSize: root.iconSize
            open: root.interactionActive
            dot: root.shownAppIds.length > 0
        }
    }

    // ---- popup rows ----
    component SectionLabel: StyledText {
        width: parent ? parent.width : 0
        leftPadding: Theme.spacingS
        topPadding: Theme.spacingXS
        bottomPadding: 2
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
        color: Theme.surfaceVariantText
    }

    component EntryRow: Rectangle {
        id: row

        property string iconSource: ""
        property string fallbackIcon: "apps"
        property string title: ""
        property string subtitle: ""
        property bool showEnd: false
        signal leftClicked
        signal rightClicked
        signal endClicked

        width: parent ? parent.width : 0
        height: 52
        radius: Theme.cornerRadius
        color: Theme.withAlpha(Theme.onSurface, rowArea.pressed ? Theme.stateLayerPressed : (rowArea.containsMouse || endArea.containsMouse) ? Theme.stateLayerHover : 0)

        MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    row.rightClicked();
                else
                    row.leftClicked();
            }
        }

        Item {
            id: iconBox
            x: Theme.spacingS + 2
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28

            IconImage {
                id: iconImage
                anchors.fill: parent
                source: row.iconSource
                asynchronous: true
                smooth: true
                visible: status === Image.Ready
            }

            DIcon {
                anchors.centerIn: parent
                visible: !iconImage.visible
                name: row.fallbackIcon
                size: 24
                color: Theme.surfaceText
            }
        }

        Column {
            anchors.left: iconBox.right
            anchors.leftMargin: Theme.spacingM
            anchors.right: endButton.visible ? endButton.left : parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            StyledText {
                width: parent.width
                text: row.title
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceText
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }

            StyledText {
                width: parent.width
                visible: text.length > 0
                text: row.subtitle
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
        }

        // 結束 (quit), like Task Manager's End task
        Rectangle {
            id: endButton
            visible: row.showEnd
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            width: endLabel.implicitWidth + Theme.spacingM * 2
            height: 28
            radius: Theme.cornerRadiusFull
            color: endArea.containsMouse ? Theme.withAlpha(Theme.error, endArea.pressed ? 0.24 : 0.16) : "transparent"
            border.width: 1
            border.color: endArea.containsMouse ? Theme.withAlpha(Theme.error, 0.6) : Theme.withAlpha(Theme.surfaceText, 0.22)

            StyledText {
                id: endLabel
                anchors.centerIn: parent
                text: "結束"
                font.pixelSize: Theme.fontSizeSmall
                color: endArea.containsMouse ? Theme.error : Theme.surfaceVariantText
            }

            MouseArea {
                id: endArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.endClicked()
            }
        }
    }

    component MenuRow: Rectangle {
        id: menuRow

        property string text: ""
        property string iconName: ""
        property bool separator: false
        property bool active: true
        property bool danger: false
        signal activated

        width: parent ? parent.width : 0
        height: separator ? Theme.spacingS + 1 : 36
        radius: Theme.cornerRadiusS
        color: separator ? "transparent" : Theme.withAlpha(Theme.onSurface, menuArea.pressed ? Theme.stateLayerPressed : menuArea.containsMouse ? Theme.stateLayerHover : 0)
        opacity: active ? 1 : 0.4

        Rectangle {
            visible: menuRow.separator
            anchors.centerIn: parent
            width: parent.width - Theme.spacingS * 2
            height: 1
            color: Theme.withAlpha(Theme.surfaceText, 0.12)
        }

        Row {
            visible: !menuRow.separator
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS + 2
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingS

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: menuRow.iconName
                size: 18
                color: menuRow.danger ? Theme.error : Theme.surfaceText
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: menuRow.text
                font.pixelSize: Theme.fontSizeMedium
                color: menuRow.danger ? Theme.error : Theme.surfaceText
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
        }

        MouseArea {
            id: menuArea
            anchors.fill: parent
            enabled: !menuRow.separator && menuRow.active
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: menuRow.activated()
        }
    }

    // ---- the popup ----
    popoutWidth: 320

    popoutContent: Component {
        Column {
            id: panel

            property var closePopout: null
            property var parentPopout: null

            width: parent ? parent.width : root.popoutWidth
            spacing: Theme.spacingXS

            function close() {
                if (panel.closePopout)
                    panel.closePopout();
            }

            function showMenu(id) {
                root.menuFor = id;
            }

            function back() {
                root.menuFor = "";
            }

            Connections {
                target: panel.parentPopout
                ignoreUnknownSignals: true
                function onShouldBeVisibleChanged() {
                    if (!panel.parentPopout.shouldBeVisible)
                        root.menuFor = "";
                }
            }

            // -- the list --
            Column {
                width: parent.width
                visible: root.menuFor === ""
                spacing: 2

                SectionLabel {
                    text: "視窗已關閉、仍在背景執行"
                }

                Repeater {
                    model: root.shownAppIds

                    EntryRow {
                        required property string modelData

                        iconSource: root.appIcon(modelData)
                        title: root.appInfo[modelData]?.name || modelData
                        subtitle: root.appSubtitle(modelData)
                        showEnd: true
                        onLeftClicked: {
                            root.openApp(modelData);
                            panel.close();
                        }
                        onRightClicked: panel.showMenu(modelData)
                        onEndClicked: root.endApp(modelData)
                    }
                }

                Item {
                    visible: root.shownAppIds.length === 0
                    width: parent.width
                    height: 40

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingS + 2
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingS

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "check_circle"
                            size: 20
                            color: Theme.surfaceVariantText
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "沒有程式在背景執行"
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.surfaceVariantText
                        }
                    }
                }
            }

            // -- a menu, in place of the list --
            Column {
                width: parent.width
                visible: root.menuFor !== ""
                spacing: 2

                MenuRow {
                    iconName: "arrow_back"
                    text: root.appInfo[root.menuFor]?.name || root.menuFor
                    onActivated: panel.back()
                }

                MenuRow {
                    separator: true
                }

                MenuRow {
                    iconName: "open_in_new"
                    text: "開啟視窗"
                    active: root.menuFor !== "" && !!root.appEntry(root.menuFor)
                    onActivated: {
                        root.openApp(root.menuFor);
                        panel.close();
                    }
                }

                MenuRow {
                    iconName: "close"
                    danger: true
                    text: "結束程式"
                    onActivated: {
                        root.endApp(root.menuFor);
                        panel.back();
                    }
                }
            }
        }
    }
}
