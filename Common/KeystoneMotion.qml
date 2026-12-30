pragma Singleton
import QtQuick
import Quickshell
import qs.Services

Singleton {
    readonly property int type: Easing.BezierSpline
    readonly property int expandingDuration: PerfMode.enabled ? 0 : 500
    readonly property int shrinkingDuration: PerfMode.enabled ? 0 : 360
    readonly property int radiusDuration: PerfMode.enabled ? 0 : 350
    readonly property int hoverDuration: PerfMode.enabled ? 0 : 360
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
    readonly property int audioExpandDuration: PerfMode.enabled ? 0 : 300
    readonly property int audioContentEnterDuration: PerfMode.enabled ? 0 : 180
    readonly property int audioContentExitDuration: PerfMode.enabled ? 0 : 120
    readonly property int audioCollapseDuration: PerfMode.enabled ? 0 : 240
}
