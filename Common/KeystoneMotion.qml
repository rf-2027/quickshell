pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    property bool instant: false

    readonly property int type: Easing.BezierSpline
    readonly property int expandingDuration: root.instant ? 0 : 500
    readonly property int shrinkingDuration: root.instant ? 0 : 360
    readonly property int radiusDuration: root.instant ? 0 : 350
    readonly property int hoverDuration: root.instant ? 0 : 360
    readonly property var expandingBezier: [0.1, 0.68, 0.28, 1.02, 0.64, 1.035, 0.78, 1.035, 0.96, 1, 1, 1]
    readonly property var shrinkingBezier: [0.16, 0.68, 0.36, 1, 1, 1]
    readonly property var hoverBezier: [0.2, 0, 0, 1, 1, 1]
    readonly property var radiusBezier: shrinkingBezier
    readonly property int hoverWidthDelta: 20
    readonly property int hoverHeightDelta: 8
    readonly property int hoverRadiusDelta: 3
    readonly property int audioRecordingWidth: 320
    readonly property int audioRecordingHeight: 56
    readonly property int verticalAudioRecordingWidth: 56
    readonly property int verticalAudioRecordingHeight: 320
    readonly property int audioExpandDuration: root.instant ? 0 : 300
    readonly property int audioContentEnterDuration: root.instant ? 0 : 180
    readonly property int audioContentExitDuration: root.instant ? 0 : 120
    readonly property int audioCollapseDuration: root.instant ? 0 : 240
}
