pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// Claude (dms-ui-patch 20, user request 2026-12-28): an external display that was never used before starts
// without desktop widgets. Widgets set to "all displays" show only on the laptop screen and on displays
// switched on in ~/.local/state/claude-widget-displays.json ({"<model or output name>": true/false});
// Settings > Desktop widgets > "Widgets on each display" flips them. Positions stay in dms's own session.json,
// so switching a display off and on again brings every widget back to its old place.
// A widget that names a display in its own "Displays" setting always shows there.
Singleton {
    id: root

    property var displays: ({})

    function keyFor(screen) {
        return screen?.model || screen?.name || "";
    }

    function isLaptopScreen(screen) {
        return /^(eDP|LVDS|DSI)/i.test(screen?.name ?? "");
    }

    function enabledOn(screen) {
        return displays[keyFor(screen)] ?? isLaptopScreen(screen);
    }

    function setEnabled(screen, enabled) {
        const key = keyFor(screen);
        if (key === "")
            return;
        const updated = Object.assign({}, displays);
        updated[key] = enabled;
        displays = updated;
        stateFile.setText(JSON.stringify(updated, null, 2) + "\n");
    }

    function showsOnScreen(prefs, screen) {
        if (!DesktopWidgetRegistry.showsOnScreen(prefs, screen))
            return false;
        const all = !Array.isArray(prefs) || prefs.length === 0 || prefs.includes("all");
        return !all || enabledOn(screen);
    }

    // A widget added while editing a display that has none yet belongs to that display only.
    function configForNew(config, screen) {
        if (!screen || enabledOn(screen))
            return config;
        return Object.assign({}, config, {
            "displayPreferences": [SettingsData.getScreenDisplayName(screen)]
        });
    }

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.local/state/claude-widget-displays.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                root.displays = JSON.parse(text()) || {};
            } catch (e) {
                console.warn("claude-widget-displays.json:", e);
            }
        }
    }
}
