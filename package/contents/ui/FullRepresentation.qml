import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC

import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.notification

PlasmaExtras.Representation {
    id: fullRep
    readonly property var info: vantageMgr.snapshot
    readonly property bool profiles: !!info.profile && !!info.choices
    readonly property bool auxiliary: !!info.mode && ["0", "1"].includes(info.online) && info.geek === "0"
    readonly property bool thermal: !!info.temp || !!info.fan || !!info.pl1
    readonly property bool battery: !!info.capacity || !!info.charge_types
    readonly property bool controls: vantageMgr.vantageControls.some(c => vantageMgr.supported(c))
    readonly property int gap: Kirigami.Units.smallSpacing
    readonly property int margin: Kirigami.Units.largeSpacing + gap

    focus: true
    collapseMarginsHint: true
    Layout.preferredWidth: Kirigami.Units.gridUnit * 24
    Layout.preferredHeight: Math.max(Kirigami.Units.gridUnit * 22, Math.min(Kirigami.Units.gridUnit * 32, panel.implicitHeight + 2 * margin))

    Timer {
        interval: 2000
        repeat: true
        running: fullRep.visible && !!fullRep.Window.window && fullRep.Window.window.visible
        triggeredOnStart: true
        onTriggered: vantageMgr.refresh()
    }

    component Heading: RowLayout {
        property string title
        property string icon
        Layout.fillWidth: true
        spacing: fullRep.gap * 2
        Kirigami.Icon {
            source: parent.icon
            implicitWidth: Kirigami.Units.iconSizes.smallMedium
            implicitHeight: implicitWidth
        }
        Kirigami.Heading {
            Layout.fillWidth: true
            level: 3
            text: parent.title
        }
    }

    component Preset: PlasmaComponents.Button {
        required property string key
        property bool charging: false
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        font.bold: checked
        icon.name: checked ? "object-select-symbolic" : ""
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
            border.color: Kirigami.Theme.highlightColor
            visible: parent.checked
        }
        checked: key === (charging ? vantageMgr.charging : vantageMgr.activeMode)
        enabled: !vantageMgr.busy && (charging || fullRep.info.geek !== "1")
        onClicked: if (!checked) vantageMgr.change(charging ? "charge_types" : "profile", key)
    }

    component Metric: RowLayout {
        required property string label
        required property string value
        Layout.fillWidth: true
        spacing: fullRep.gap
        visible: value.length > 0
        PlasmaExtras.DescriptiveLabel { text: parent.label }
        PlasmaComponents.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            text: parent.value
            font.weight: Font.DemiBold
        }
    }

    contentItem: PlasmaComponents.ScrollView {
        id: scroll
        QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff
        leftPadding: fullRep.margin + fullRep.gap
        rightPadding: fullRep.margin + fullRep.gap
        topPadding: fullRep.margin
        bottomPadding: fullRep.margin
        contentWidth: availableWidth
        contentHeight: panel.implicitHeight

        ColumnLayout {
            id: panel
            width: scroll.availableWidth
            spacing: fullRep.gap * 2

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                type: Kirigami.MessageType.Error
                visible: !!vantageMgr.error
                text: vantageMgr.error
                showCloseButton: true
                onVisibleChanged: if (!visible) vantageMgr.error = ""
            }

            Heading {
                visible: profiles || thermal
                title: i18n("Performance and cooling")
                icon: "speedometer"
                PlasmaComponents.Button {
                    visible: profiles && ["balanced", "performance", "power-saver"].includes(info.configured) && info.choices.includes('"' + info.configured + '"')
                    enabled: !vantageMgr.busy && info.geek !== "1" && vantageMgr.activeMode !== info.configured
                    flat: true
                    icon.name: "edit-undo"
                    text: vantageMgr.activeMode === info.configured ? i18n("System default") : i18n("Restore default")
                    onClicked: vantageMgr.change("profile", info.configured)
                }
            }

            RowLayout {
                visible: profiles
                Layout.fillWidth: true
                Repeater {
                    model: ["power-saver", "balanced", "performance"]
                    Preset {
                        required property int index
                        required property string modelData
                        key: modelData
                        visible: (info.choices || "").includes('"' + key + '"')
                        text: [i18n("Power saver"), i18n("Balanced"), i18n("Performance")][index]
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: profiles && auxiliary
                Preset { key: "aqm"; text: i18n("Quiet · AQM") }
                Preset { key: "apm"; text: i18n("Boost · APM") }
            }
            PlasmaExtras.DescriptiveLabel {
                Layout.fillWidth: true
                visible: info.mode === "apm" || info.mode === "aqm"
                wrapMode: Text.WordWrap
                text: i18n("KDE uses Balanced. Changing power source clears this preset.")
            }
            GridLayout {
                visible: thermal
                Layout.fillWidth: true
                columns: 2
                uniformCellWidths: true
                columnSpacing: fullRep.margin * 2
                rowSpacing: fullRep.gap
                Metric { label: "CPU"; value: info.temp ? Math.round(info.temp / 1000) + " °C" : "" }
                Metric { label: i18n("Fan"); value: info.fan ? info.fan + " RPM" : "" }
                Metric {
                    label: "PL1 / PL2"
                    value: info.pl1 && info.pl2 ? (info.pl1 / 1e6) + " / " + (info.pl2 / 1e6) + " W" : ""
                }
                Metric {
                    label: "TCC"
                    value: info.offset && info.critical ? (info.critical / 1000 - info.offset) + " °C" : ""
                }
            }

            Kirigami.Separator { Layout.fillWidth: true; visible: battery && (profiles || thermal) }

            Heading {
                visible: battery
                title: i18n("Battery and power")
                icon: "battery"
                PlasmaExtras.DescriptiveLabel {
                    text: {
                        const states = { "Full": i18n("Full"), "Charging": i18n("Charging"),
                            "Not charging": i18n("Not charging"), "Discharging": i18n("Discharging") }
                        return info.capacity ? (states[info.status] || "") + "  " + info.capacity + "%" : ""
                    }
                }
            }
            RowLayout {
                visible: !!info.charge_types
                Layout.fillWidth: true
                Repeater {
                    model: vantageMgr.chargingModes
                    Preset {
                        required property int index
                        required property string modelData
                        key: modelData
                        charging: true
                        visible: (info.charge_types || "").replace(/[\[\]]/g, "").split(" ").includes(key)
                        text: [i18n("Fast"), i18n("Standard"), i18n("Long life")][index]
                        QQC.ToolTip.visible: hovered
                        QQC.ToolTip.delay: Kirigami.Units.toolTipDelay
                        QQC.ToolTip.text: i18n("Fast charges as quickly as the firmware permits. Standard uses normal charging. Long life limits the maximum charge level to extend battery lifespan.")
                    }
                }
            }
            GridLayout {
                visible: battery && (!!info.adapter || !!info.energy)
                Layout.fillWidth: true
                columns: 2
                uniformCellWidths: true
                columnSpacing: fullRep.margin * 2
                Metric {
                    label: i18n("AC rating")
                    value: info.online === "1" && Number(info.adapter) > 0 ? info.adapter / 1000 + " W" : ""
                }
                Metric {
                    label: i18n("System power")
                    value: !info.energy ? "" : isFinite(vantageMgr.watts) ? vantageMgr.watts.toFixed(1) + " W" : "—"
                }
            }

            Kirigami.Separator { Layout.fillWidth: true; visible: controls && (battery || profiles || thermal) }
            Heading { visible: controls; title: i18n("Device controls"); icon: "input-keyboard" }

            Repeater {
                model: vantageMgr.vantageControls
                RowLayout {
                    required property var modelData
                    readonly property bool reboot: !!modelData.reboot && vantageMgr.rebootNeeded
                    visible: vantageMgr.supported(modelData)
                    Layout.fillWidth: true
                    spacing: fullRep.gap * 2
                    Kirigami.Icon {
                        source: modelData.param === "fn_lock" ? "input-keyboard-symbolic"
                              : modelData.param === "usb_charging" ? "drive-removable-media-usb"
                              : Qt.resolvedUrl("../../assets/icons/" + modelData.pIcon + ".svg")
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium
                        implicitHeight: implicitWidth
                        isMask: true
                        color: Kirigami.Theme.textColor
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        PlasmaComponents.Label { text: modelData.name }
                        PlasmaExtras.DescriptiveLabel {
                            Layout.fillWidth: true
                            text: modelData.desc
                            wrapMode: Text.WordWrap
                        }
                    }
                    PlasmaComponents.Switch {
                        visible: !parent.reboot
                        enabled: !vantageMgr.busy
                        checked: info[modelData.param] === "1"
                        checkable: false
                        Accessible.name: modelData.name
                        QQC.ToolTip.visible: hovered
                        QQC.ToolTip.text: modelData.tip
                        onClicked: vantageMgr.change(modelData.param, checked ? 0 : 1, !!modelData.reboot)
                    }
                    PlasmaComponents.Button {
                        visible: parent.reboot
                        text: i18n("REBOOT")
                        onClicked: rebootDialog.open()
                    }
                }
            }
        }
    }

    Notification {
        id: notif
        property var restartAction: NotificationAction {
            label: i18n("Reboot now")
            onActivated: vantageMgr.reboot()
        }
        componentName: "plasma_workspace"
        eventId: "notification"
        title: "PlasmaVantage"
        iconName: "computer-laptop"
    }

    Connections {
        target: vantageMgr
        function onChanged(label, value, restart) {
            notif.text = restart ? i18n("%1 will be %2 after restart.", label, value) : i18n("%1 · %2", label, value)
            notif.actions = restart ? [notif.restartAction] : []
            notif.sendEvent()
        }
        function onRequestRestart() { if (root.expanded) rebootDialog.open() }
    }

    Kirigami.PromptDialog {
        id: rebootDialog
        title: i18n("Reboot required")
        subtitle: i18n("The system needs to be restarted for this setting to take effect, do you want to reboot now?")
        standardButtons: Kirigami.Dialog.Ok | Kirigami.Dialog.Cancel
        onAccepted: vantageMgr.reboot()
    }
}
