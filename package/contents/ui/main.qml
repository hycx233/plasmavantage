import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

PlasmoidItem {
    id: root

    VantageManager { id: vantageMgr }

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}

    switchWidth: Kirigami.Units.gridUnit * 20
    switchHeight: Kirigami.Units.gridUnit * 10

    Plasmoid.icon: Qt.resolvedUrl("../../assets/plasmoid.svg")
    Plasmoid.status: PlasmaCore.Types.ActiveStatus

    onExpandedChanged: if (root.expanded) vantageMgr.refresh()
}
