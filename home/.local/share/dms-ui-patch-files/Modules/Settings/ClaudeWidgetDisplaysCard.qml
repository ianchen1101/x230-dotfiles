pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.Modules.Settings.Widgets

// Claude (dms-ui-patch 20): one switch per connected display, see Services/ClaudeWidgetDisplays.qml
SettingsCard {
    id: root

    settingKey: "claudeWidgetDisplays"
    tags: ["desktop", "widgets", "display", "monitor", "screen", "external", "projector"]
    width: parent?.width ?? 0
    iconName: "monitor"
    title: I18n.tr("Widgets on each display")

    Repeater {
        model: ShellLayout.realScreens

        delegate: SettingsToggleRow {
            required property var modelData

            iconName: ClaudeWidgetDisplays.isLaptopScreen(modelData) ? "laptop" : "desktop_windows"
            text: ClaudeWidgetDisplays.isLaptopScreen(modelData) ? I18n.tr("Laptop screen") : ClaudeWidgetDisplays.keyFor(modelData)
            description: modelData.name
            checked: ClaudeWidgetDisplays.enabledOn(modelData)
            onToggled: checked => ClaudeWidgetDisplays.setEnabled(modelData, checked)
        }
    }

    SettingsRow {
        iconName: "info"
        title: I18n.tr("New displays start without widgets")
        subtitle: I18n.tr("Displays you used before keep their widgets and positions")
    }
}
