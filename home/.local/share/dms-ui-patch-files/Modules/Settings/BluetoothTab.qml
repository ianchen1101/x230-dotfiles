pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.Common
import qs.Modules.Settings.Widgets
import qs.Modals.Common
import qs.Services
import qs.DCommon.Widgets

// Claude (dms-ui-patch patch 15, 2026-12-09): Settings > Bluetooth, right under Network in the sidebar.
// Uses the same BluetoothService calls as the Control Center's Bluetooth page
// (Modules/ControlCenter/Details/BluetoothDetail.qml), laid out like the Wi-Fi page.
// Opening the page scans for nearby devices by itself; a scan stops after scanSeconds.
Item {
    id: bluetoothTab

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    readonly property var adapter: BluetoothService.adapter
    readonly property bool adapterOn: BluetoothService.available && (adapter?.enabled ?? false)
    readonly property bool discovering: adapter?.discovering ?? false
    readonly property int scanSeconds: 60
    readonly property int connectedCount: adapter?.devices ? adapter.devices.values.filter(d => d?.connected).length : 0
    readonly property var nearbyDevices: {
        if (!adapterOn || !adapter?.devices)
            return [];
        return adapter.devices.values.filter(d => d && !d.paired && !d.trusted && !d.blocked);
    }
    readonly property int unnamedCount: nearbyDevices.filter(d => !BluetoothService.hasRealName(d)).length
    property var devicesBeingPaired: new Set()
    property bool scanStartedHere: false

    function startScan() {
        if (!adapter || !adapterOn)
            return;
        if (!adapter.discovering)
            adapter.discovering = true;
        scanStartedHere = true;
        scanTimer.restart();
    }

    function stopScan() {
        scanTimer.stop();
        scanStartedHere = false;
        if (adapter && adapter.discovering)
            adapter.discovering = false;
    }

    function toggleScan() {
        if (discovering)
            stopScan();
        else
            startScan();
    }

    function isBeingPaired(address) {
        return devicesBeingPaired.has(address);
    }

    function toggleConnection(device) {
        if (!device)
            return;
        if (device.connected) {
            device.disconnect();
            return;
        }
        BluetoothService.connectDeviceWithTrust(device);
    }

    function pair(device) {
        if (!device)
            return;
        const address = device.address;
        const pairing = devicesBeingPaired;
        pairing.add(address);
        devicesBeingPairedChanged();
        BluetoothService.pairDevice(device, response => {
            pairing.delete(address);
            bluetoothTab.devicesBeingPairedChanged();
            if (response?.error) {
                ToastService.showError(I18n.tr("Pairing failed"), response.error);
                return;
            }
            // Pairing alone does not bring up audio or input: connect right away, like other desktops do
            try {
                if (device && !device.connected && device.state !== BluetoothDeviceState.Connecting)
                    BluetoothService.connectDeviceWithTrust(device);
            } catch (e) {
                // the device went away while pairing; it shows up again under My devices if it paired
            }
            if (!BluetoothService.enhancedPairingAvailable)
                ToastService.showInfo(I18n.tr("Device paired"));
        });
    }

    function forget(device) {
        if (!device)
            return;
        if (!BluetoothService.enhancedPairingAvailable) {
            device.forget();
            return;
        }
        DMSService.bluetoothRemove(BluetoothService.getDevicePath(device), response => {
            if (response?.error)
                ToastService.showError(I18n.tr("Failed to remove device"), response.error);
        });
    }

    onAdapterOnChanged: {
        if (adapterOn)
            Qt.callLater(startScan);
        else
            scanTimer.stop();
    }

    Component.onCompleted: {
        if (adapterOn)
            Qt.callLater(startScan);
    }

    Component.onDestruction: {
        if (scanStartedHere && adapter && adapter.discovering)
            adapter.discovering = false;
    }

    Timer {
        id: scanTimer
        interval: bluetoothTab.scanSeconds * 1000
        onTriggered: bluetoothTab.stopScan()
    }

    ConfirmModal {
        id: forgetConfirm
    }

    // PIN / passkey prompts from the dms backend's pairing agent (the Control Center page does the same)
    Connections {
        target: DMSService

        function onBluetoothPairingRequest(data) {
            const modal = PopoutService.ensureBluetoothPairingModal();
            if (!modal || modal.token === data.token)
                return;
            modal.show(data);
        }
    }

    ScriptModel {
        id: pairedModel
        objectProp: "address"
        values: {
            if (!bluetoothTab.adapter?.devices)
                return [];
            const devices = bluetoothTab.adapter.devices.values.filter(d => d && (d.paired || d.trusted));
            devices.sort((a, b) => {
                if (a.connected !== b.connected)
                    return a.connected ? -1 : 1;
                return (a.name || a.deviceName || "").localeCompare(b.name || b.deviceName || "");
            });
            return devices;
        }
    }

    ScriptModel {
        id: availableModel
        objectProp: "address"
        values: BluetoothService.sortDevices(bluetoothTab.nearbyDevices.filter(d => BluetoothService.hasRealName(d)))
    }

    SettingsPage {
        id: mainColumn

        SettingsCard {
            id: adapterCard

            width: parent.width
            settingKey: "bluetoothAdapter"
            tags: ["bluetooth", "adapter", "radio", "power", "on", "off", "discoverable", "visible"]

            SettingsRow {
                title: I18n.tr("Bluetooth")
                subtitle: {
                    if (!BluetoothService.available)
                        return I18n.tr("No Bluetooth adapter found");
                    if (!bluetoothTab.adapterOn)
                        return I18n.tr("Disabled");
                    if (bluetoothTab.connectedCount > 0)
                        return I18n.tr("%1 connected", "bluetooth status, %1 is the number of connected devices").arg(bluetoothTab.connectedCount);
                    return I18n.tr("Not connected");
                }

                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: bluetoothTab.adapterOn
                    enabled: BluetoothService.available
                    onToggled: BluetoothService.toggleBluetooth()
                }
            }

            SettingsNoteRow {
                visible: !BluetoothService.available
                text: BluetoothService.bluetoothBridgeAvailable ? I18n.tr("The Bluetooth service started after the shell, so the shell cannot use it yet. Restart the shell once to fix this.") : I18n.tr("No Bluetooth adapter. If the wireless switch on the side of the laptop is off, turn it on, then restart the shell.")
            }

            SettingsRow {
                visible: !BluetoothService.available
                title: I18n.tr("Restart shell")
                subtitle: I18n.tr("The bar, dock and this window close and come back in a few seconds")

                DButton {
                    anchors.verticalCenter: parent.verticalCenter
                    buttonHeight: Theme.buttonHeightXS
                    iconName: "restart_alt"
                    iconSize: Theme.iconSizeSmall
                    text: I18n.tr("Restart")
                    variant: "tonal"
                    onClicked: Quickshell.execDetached(["systemctl", "--user", "restart", "dms.service"])
                }
            }

            SettingsRow {
                visible: bluetoothTab.adapterOn
                title: I18n.tr("Visible to other devices")
                subtitle: (bluetoothTab.adapter?.discoverable ?? false) ? I18n.tr("Other devices see this computer as \"%1\"").arg(bluetoothTab.adapter?.name ?? "") : I18n.tr("Only needed when pairing from a phone or another computer")

                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: bluetoothTab.adapter?.discoverable ?? false
                    onToggled: checked => {
                        if (bluetoothTab.adapter)
                            bluetoothTab.adapter.discoverable = checked;
                    }
                }
            }
        }

        SettingsCard {
            id: pairedCard

            width: parent.width
            title: I18n.tr("My devices")
            iconName: "devices"
            settingKey: "bluetoothPaired"
            tags: ["bluetooth", "paired", "devices", "connect", "disconnect", "forget", "headphones", "headset", "mouse", "keyboard"]
            visible: bluetoothTab.adapterOn

            headerActions: [
                StyledText {
                    text: pairedRepeater.count
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    anchors.verticalCenter: parent.verticalCenter
                }
            ]

            SettingsRow {
                visible: pairedRepeater.count === 0
                subtitle: I18n.tr("No paired devices yet. Put your headphones or mouse into pairing mode, then pick it under Available devices.")
            }

            Repeater {
                id: pairedRepeater
                model: pairedModel

                delegate: SettingsRow {
                    id: pairedRow

                    required property var modelData

                    readonly property bool isConnecting: modelData.state === BluetoothDeviceState.Connecting
                    readonly property bool isDisconnecting: modelData.state === BluetoothDeviceState.Disconnecting
                    readonly property bool isBusy: isConnecting || isDisconnecting
                    readonly property bool isConnected: modelData.connected
                    readonly property string codec: BluetoothService.deviceCodecs[modelData.address] || ""
                    readonly property string deviceName: modelData.name || modelData.deviceName || I18n.tr("Unknown Device")

                    Component.onCompleted: {
                        if (isConnected && BluetoothService.isAudioDevice(modelData))
                            BluetoothService.refreshDeviceCodec(modelData);
                    }

                    title: deviceName
                    active: isConnected
                    subtitle: {
                        if (isConnecting)
                            return I18n.tr("Connecting...");
                        if (isDisconnecting)
                            return I18n.tr("Disconnecting...");
                        const parts = [isConnected ? I18n.tr("Connected") : I18n.tr("Not connected")];
                        if (isConnected && codec)
                            parts.push(codec);
                        if (modelData.batteryAvailable)
                            parts.push(I18n.tr("Battery") + " " + Math.round(modelData.battery * 100) + "%");
                        return parts.join(" • ");
                    }
                    subtitleColor: isBusy ? Theme.warning : supportingContentColor
                    clickable: !isBusy
                    onClicked: bluetoothTab.toggleConnection(modelData)

                    leading: [
                        DSpinner {
                            size: Theme.iconSizeMedium
                            strokeWidth: 2
                            color: Theme.warning
                            running: pairedRow.isBusy
                            visible: pairedRow.isBusy
                            anchors.verticalCenter: parent.verticalCenter
                        },
                        DIcon {
                            visible: !pairedRow.isBusy
                            name: BluetoothService.getDeviceIcon(pairedRow.modelData)
                            size: Theme.iconSizeMedium
                            color: pairedRow.contentColor
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    ]

                    DButton {
                        anchors.verticalCenter: parent.verticalCenter
                        buttonHeight: Theme.buttonHeightXS
                        variant: "tonal"
                        text: pairedRow.isConnected ? I18n.tr("Disconnect") : I18n.tr("Connect")
                        enabled: !pairedRow.isBusy
                        onClicked: bluetoothTab.toggleConnection(pairedRow.modelData)
                    }

                    DActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "delete"
                        iconSize: Theme.iconSizeSmall
                        tooltipText: I18n.tr("Forget Device")
                        onClicked: forgetConfirm.showWithOptions({
                            title: I18n.tr("Forget Device"),
                            message: I18n.tr("Forget \"%1\"? You will have to pair it again to use it.", "bluetooth, %1 is the device name").arg(pairedRow.deviceName),
                            confirmText: I18n.tr("Forget", "verb, remove a saved wifi network, button"),
                            danger: true,
                            onConfirm: () => bluetoothTab.forget(pairedRow.modelData)
                        })
                    }
                }
            }
        }

        SettingsCard {
            id: availableCard

            width: parent.width
            title: I18n.tr("Available devices")
            iconName: "bluetooth_searching"
            settingKey: "bluetoothAvailable"
            tags: ["bluetooth", "scan", "search", "nearby", "pair", "pairing", "new", "add", "headphones", "mouse", "keyboard"]
            visible: bluetoothTab.adapterOn

            headerActions: [
                StyledText {
                    text: availableRepeater.count
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    anchors.verticalCenter: parent.verticalCenter
                },
                DButton {
                    anchors.verticalCenter: parent.verticalCenter
                    buttonHeight: Theme.buttonHeightXS
                    iconName: bluetoothTab.discovering ? "stop" : "bluetooth_searching"
                    iconSize: Theme.iconSizeSmall
                    text: bluetoothTab.discovering ? I18n.tr("Scanning...") : I18n.tr("Scan")
                    variant: "tonal"
                    onClicked: bluetoothTab.toggleScan()
                }
            ]

            SettingsRow {
                visible: bluetoothTab.discovering && availableRepeater.count === 0
                body: Column {
                    width: parent.width
                    spacing: Theme.spacingS

                    DLoadingIndicator {
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    StyledText {
                        text: I18n.tr("Searching... Put the device into pairing mode (usually: hold its power or Bluetooth button until the light blinks).")
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        width: parent.width
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }

            SettingsRow {
                visible: !bluetoothTab.discovering && availableRepeater.count === 0
                subtitle: I18n.tr("Put the device into pairing mode, then press Scan.")
            }

            Repeater {
                id: availableRepeater
                model: availableModel

                delegate: SettingsRow {
                    id: availableRow

                    required property var modelData

                    readonly property bool isBusy: BluetoothService.isDeviceBusy(modelData) || bluetoothTab.isBeingPaired(modelData.address)

                    title: modelData.name || modelData.deviceName || I18n.tr("Unknown Device")
                    subtitle: isBusy ? I18n.tr("Pairing...", "bluetooth device status while pairing is in progress") : I18n.tr("Click to pair and connect")
                    subtitleColor: isBusy ? Theme.warning : supportingContentColor
                    clickable: !isBusy
                    onClicked: bluetoothTab.pair(modelData)

                    leading: [
                        DSpinner {
                            size: Theme.iconSizeMedium
                            strokeWidth: 2
                            color: Theme.warning
                            running: availableRow.isBusy
                            visible: availableRow.isBusy
                            anchors.verticalCenter: parent.verticalCenter
                        },
                        DIcon {
                            visible: !availableRow.isBusy
                            name: BluetoothService.getDeviceIcon(availableRow.modelData)
                            size: Theme.iconSizeMedium
                            color: availableRow.contentColor
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    ]

                    DButton {
                        anchors.verticalCenter: parent.verticalCenter
                        buttonHeight: Theme.buttonHeightXS
                        variant: "tonal"
                        text: availableRow.isBusy ? I18n.tr("Pairing...") : I18n.tr("Pair")
                        enabled: !availableRow.isBusy
                        onClicked: bluetoothTab.pair(availableRow.modelData)
                    }
                }
            }

            SettingsRow {
                visible: bluetoothTab.unnamedCount > 0
                subtitle: I18n.tr("%1 nearby devices without a name are hidden", "bluetooth, %1 is a number").arg(bluetoothTab.unnamedCount)
            }
        }
    }
}
