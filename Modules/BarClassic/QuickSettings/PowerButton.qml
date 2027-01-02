import qs.Modules.BarClassic.widgets
import QtQuick
import qs.Common
import qs.Services
import qs.Widgets.common

ClassicBarCircularButton {
    id: root

    property var screen: null

    iconName: "power_settings_new"
    containerColor: "transparent"
    rippleColor: Appearance.colors.colOnSurface
    iconColor: Appearance.colors.colOnSurface
    tooltipText: qsTr("Power menu")
    onClicked: PowerMenuService.open(root.screen)
}
