import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components

Item {
    id: root

    property bool vertical: false
    // "capslock" | "numlock" | "perfmode" — coincide con KeystoneSurface.sliderMode
    property string mode: "capslock"
    property bool lockEnabled: false
    readonly property string label: mode === "perfmode" ? qsTr("Work Mode") : mode === "numlock" ? qsTr(
                                                                                                       "Num Lock") :
                                                                                                   qsTr("Caps Lock")
    readonly property string stateLabel: lockEnabled ? qsTr("On") : qsTr("Off")

    Accessible.role: Accessible.StaticText
    Accessible.name: qsTr("%1: %2").arg(label).arg(stateLabel)

    GridLayout {
        anchors.centerIn: parent
        columns: root.vertical ? 1 : 3
        rowSpacing: 8
        columnSpacing: 14

        MaterialSymbol {
            Layout.alignment: Qt.AlignCenter
            text: root.mode === "perfmode" ? "speed" : root.mode === "numlock" ? "pin" : "keyboard_capslock"
            iconSize: 24
            color: root.lockEnabled ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer0
        }

        Text {
            Layout.alignment: Qt.AlignCenter
            text: root.label
            font.family: Fonts.ui
            font.pixelSize: 14
            font.weight: Font.Medium
            color: Appearance.colors.colOnLayer0
        }

        Text {
            Layout.alignment: Qt.AlignCenter
            text: root.stateLabel
            font.family: Fonts.ui
            font.pixelSize: 14
            font.weight: Font.DemiBold
            color: root.lockEnabled ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer0
        }
    }
}
