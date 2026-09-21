import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.notification

PlasmaExtras.Representation {
    id: fullRep

    focus: true
    collapseMarginsHint: true

    //implicitWidth: Kirigami.Units.gridUnit * 30
    //implicitHeight: listView.implicitHeight + header.height + Kirigami.Units.largeSpacing
    Layout.preferredWidth: Kirigami.Units.gridUnit * 30
    Layout.preferredHeight: listView.implicitHeight + header.height + Kirigami.Units.largeSpacing

    header: PlasmaExtras.BasicPlasmoidHeading {}

    contentItem: PlasmaComponents.ScrollView {
        contentWidth: availableWidth - contentItem.leftMargin - contentItem.rightMargin
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ListView {
            id: listView
            model: vantageModel

            implicitHeight: contentHeight

            topMargin: Kirigami.Units.smallSpacing
            bottomMargin: Kirigami.Units.smallSpacing
            leftMargin: Kirigami.Units.smallSpacing
            rightMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            focus: true
            reuseItems: true

            delegate: PlasmaComponents.ItemDelegate {
                property bool needsReboot: false
                enabled: controlType === "chargeMode" ? value >= 0 && value <= 2 : value == 0 || value == 1
                width: parent ? parent.width : 0
                contentItem: RowLayout {
                    Kirigami.Icon {
                        scale: 0.8
                        source: Qt.resolvedUrl("../../assets/icons/" + pIcon + ".svg")
                        color: Kirigami.Theme.colorSet
                        smooth: true
                        isMask: true
                    }
                    Column {
                        Layout.fillWidth: true
                        Kirigami.Heading {
                            width: parent.width
                            level: 3
                            text: name
                            wrapMode: Text.WordWrap
                        }
                        PlasmaExtras.DescriptiveLabel {
                            width: parent.width
                            text: desc
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                        }
                    }
                    PlasmaComponents.Button {
                        visible: controlType === "toggle"
                        enabled: value === 0 || value === 1
                        checkable: false
                        contentItem: PlasmaComponents.Label {
                            font.bold: true
                            color: {
                                if (needsReboot) return Kirigami.Theme.neutralTextColor
                                if (busy) return Kirigami.Theme.visitedLinkColor
                                if (value === 0) return Kirigami.Theme.negativeTextColor
                                if (value === 1) return Kirigami.Theme.positiveTextColor
                                return Kirigami.Theme.disabledTextColor
                            }
                            text: {
                                if (needsReboot) return i18n("REBOOT")
                                if (busy) return i18n("PENDING")
                                if (value === 0) return i18n("INACTIVE")
                                if (value === 1) return i18n("ACTIVE")
                                return i18n("N/A")
                            }
                        }
                        onPressed: {
                            if (!needsReboot && !busy) {
                                busy = true
                                tooltip.hide()
                                vantageMgr.toggleParam(module, param, 1-value)
                            }
                            else if (needsReboot && root.expanded) rebootDialog.open()
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                    PlasmaComponents.ComboBox {
                        visible: controlType === "chargeMode"
                        enabled: !busy && value >= 0 && value <= 2
                        model: [i18n("Fast"), i18n("Standard"), i18n("Long life")]
                        currentIndex: value
                        onActivated: index => {
                            if (!busy && index !== value) {
                                busy = true
                                tooltip.hide()
                                vantageMgr.toggleParam(module, param, index)
                            }
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                }

                HoverHandler { cursorShape: Qt.WhatsThisCursor }

                PlasmaComponents.ToolTip {
                    id: tooltip
                    text: tip
                }

                Notification {
                    id: notif
                    property var rebootAction: NotificationAction {
                        label: i18n("Reboot now")
                        onActivated: vantageMgr.reboot()
                    }
                    componentName: "plasma_workspace"
                    eventId: "notification"
                    title: i18n("PlasmaVanced")
                    text: {
                        if (controlType === "chargeMode") {
                            const modes = [i18n("fast"), i18n("standard"), i18n("long life")]
                            return "<b>" + name + i18n("</b> is now set to <b>") + modes[value] + "</b>."
                        }
                        let nValue = reboot ? 1-value : value
                        let pValue = nValue === 0 ? i18n("disabled") : i18n("enabled")
                        return reboot ? "<b>" + name + i18n("</b> will be <b>") + pValue + i18n("</b> after the next reboot.") : "<b>" + name + i18n("</b> is now <b>") + pValue + "</b>."
                    }
                    iconName: "computer-laptop"
                    actions: reboot ? rebootAction : []
                }

                Connections {
                    target: vantageMgr

                    function onReady(rparam, success) {
                        if (rparam === param && success) {
                            notif.sendEvent()
                            if (reboot) {
                                needsReboot = true
                                if (root.expanded) rebootDialog.open()
                            }
                        }
                    }
                }
            }
        }
    }

    Kirigami.PromptDialog {
        id: rebootDialog
        title: i18n("Reboot required")
        subtitle: i18n("The system needs to be restarted for this setting to take effect, do you want to reboot now?")
        standardButtons: Kirigami.Dialog.Ok | Kirigami.Dialog.Cancel

        onAccepted: vantageMgr.reboot()
    }

}
