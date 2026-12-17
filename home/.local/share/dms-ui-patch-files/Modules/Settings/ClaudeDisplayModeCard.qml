pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.Settings.Widgets
import qs.Modules.Settings.DisplayConfig

// Claude (dms-ui-patch 19, user request 2026-12-17): "Multiple displays" card at the top of Settings >
// Displays. Extend = each screen is its own desktop; Mirror = every other screen shows the same picture
// as the laptop screen (Windows "Duplicate"), also screens plugged in later. A click runs
// ~/.local/bin/claude-display-mode, which saves the choice in ~/.local/state/claude-display-mode and
// reloads Hyprland; hyprland.lua (apply_display_mode) does the mirroring. The cards look like dms's own
// Layout picker: a small drawing of the two screens, the label in the accent colour when chosen.
SettingsCard {
    id: root

    width: parent?.width ?? 0
    iconName: "connected_tv"
    title: I18n.tr("Multiple displays")
    tags: ["display", "monitor", "screen", "mirror", "duplicate", "extend", "projector", "external"]

    readonly property string stateFile: Quickshell.env("HOME") + "/.local/state/claude-display-mode"
    readonly property string script: Quickshell.env("HOME") + "/.local/bin/claude-display-mode"
    property string mode: "extend"
    property bool busy: false
    readonly property int screenCount: Object.keys(DisplayConfigState.outputs || {}).length

    readonly property var choices: [
        {
            "key": "extend",
            "label": I18n.tr("Extend", "multiple displays mode: each screen is its own desktop")
        },
        {
            "key": "mirror",
            "label": I18n.tr("Mirror", "multiple displays mode: other screens show the laptop screen")
        }
    ]

    function choose(key) {
        if (key === root.mode || root.busy)
            return;
        root.mode = key;
        root.busy = true;
        Proc.runCommand("claude-display-mode", [root.script, key], (output, exitCode) => {
            root.busy = false;
            stateView.reload();
            if (exitCode !== 0)
                ToastService.showError(I18n.tr("Could not switch displays"), output);
        });
    }

    FileView {
        id: stateView
        path: root.stateFile
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.mode = text().trim() === "mirror" ? "mirror" : "extend"
    }

    SettingsRow {
        title: I18n.tr("When another screen is connected")
        subtitle: {
            const what = root.mode === "mirror" ? I18n.tr("Other screens show the same picture as the laptop screen") : I18n.tr("Each screen has its own desktop");
            return root.screenCount > 1 ? what : what + " · " + I18n.tr("no other screen connected now");
        }

        body: GridLayout {
            id: picker

            readonly property real previewWidth: Math.round(Theme.iconSize * 6)

            width: parent?.width ?? 0
            columns: 2
            columnSpacing: Theme.spacingS
            rowSpacing: Theme.spacingS

            Repeater {
                model: root.choices

                Rectangle {
                    id: modeCard
                    required property var modelData
                    readonly property bool isActive: root.mode === modelData.key
                    readonly property bool mirrored: modelData.key === "mirror"

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    implicitHeight: cardContent.implicitHeight + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: SettingsMetrics.rowColor
                    border.width: isActive ? Theme.outlineWidthFocused : Theme.layerOutlineWidth
                    border.color: isActive ? Theme.primary : Theme.outlineMedium
                    opacity: root.busy && !isActive ? SettingsMetrics.disabledOpacity : 1

                    Behavior on border.color {
                        ColorAnimation {
                            duration: Theme.shortDuration
                        }
                    }

                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.label
                    Accessible.checkable: true
                    Accessible.checked: isActive
                    Accessible.onPressAction: root.choose(modelData.key)
                    Keys.onSpacePressed: root.choose(modelData.key)
                    Keys.onEnterPressed: root.choose(modelData.key)
                    Keys.onReturnPressed: root.choose(modelData.key)

                    FocusRing {
                        id: cardRing
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: Theme.primary
                        opacity: cardRing.visible ? Theme.stateLayerFocus : modeMouse.containsMouse ? Theme.stateLayerHover : 0
                    }

                    Column {
                        id: cardContent

                        anchors.centerIn: parent
                        width: Math.max(0, parent.width - Theme.spacingM * 2)
                        spacing: Theme.spacingS

                        // The drawing: a laptop on the left, a monitor on its stand on the right
                        Item {
                            id: scene
                            readonly property real w: Math.min(picker.previewWidth, cardContent.width)
                            width: w
                            height: Math.round(w * 0.5)
                            anchors.horizontalCenter: parent.horizontalCenter

                            // laptop screen + keyboard deck
                            MiniScreen {
                                id: laptopScreen
                                x: 0
                                width: Math.round(scene.w * 0.40)
                                height: Math.round(width * 0.5625)
                                anchors.bottom: deck.top
                                label: "1"
                            }
                            Rectangle {
                                id: deck
                                x: laptopScreen.x - Math.round(scene.w * 0.03)
                                width: laptopScreen.width + Math.round(scene.w * 0.06)
                                height: Math.max(2, Math.round(scene.w * 0.03))
                                anchors.bottom: parent.bottom
                                radius: height / 2
                                color: Theme.outline
                            }

                            // monitor + stand
                            MiniScreen {
                                id: monitorScreen
                                x: scene.w - width
                                width: Math.round(scene.w * 0.52)
                                height: Math.round(width * 0.5625)
                                anchors.bottom: neck.top
                                label: modeCard.mirrored ? "1" : "2"
                            }
                            Rectangle {
                                id: neck
                                anchors.horizontalCenter: monitorScreen.horizontalCenter
                                anchors.bottom: foot.top
                                width: Math.max(2, Math.round(scene.w * 0.04))
                                height: Math.max(3, Math.round(scene.w * 0.05))
                                color: Theme.outline
                            }
                            Rectangle {
                                id: foot
                                anchors.horizontalCenter: monitorScreen.horizontalCenter
                                anchors.bottom: parent.bottom
                                width: Math.round(scene.w * 0.18)
                                height: deck.height
                                radius: height / 2
                                color: Theme.outline
                            }
                        }

                        StyledText {
                            width: parent.width
                            text: modeCard.modelData.label
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Theme.fontWeightMedium
                            color: modeCard.isActive ? Theme.primary : Theme.surfaceText
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                        }
                    }

                    MouseArea {
                        id: modeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: root.busy ? Qt.BusyCursor : Qt.PointingHandCursor
                        onClicked: {
                            cardRing.pointerFocused = true;
                            modeCard.forceActiveFocus(Qt.MouseFocusReason);
                            root.choose(modeCard.modelData.key);
                        }
                    }
                }
            }
        }
    }

    // One screen of the drawing: a top bar strip and a big number, like Windows' display numbers.
    // Extend shows 1 and 2 (two desktops), Mirror shows 1 on both (the same picture).
    component MiniScreen: Rectangle {
        id: screen
        property string label: "1"
        readonly property real pad: Math.max(2, Math.round(width * 0.06))

        radius: Theme.spacingXS
        color: SettingsMetrics.controlColor
        border.width: Theme.outlineWidth
        border.color: Theme.outline

        Rectangle {
            id: topStrip
            x: screen.pad
            y: screen.pad
            width: screen.width - screen.pad * 2
            height: Math.max(2, Math.round(screen.height * 0.1))
            radius: height / 2
            color: Theme.outlineMedium
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: Math.round(topStrip.height / 2)
            text: screen.label
            font.pixelSize: Math.round(screen.height * 0.5)
            font.weight: Font.Bold
            color: Theme.primary
        }
    }
}
