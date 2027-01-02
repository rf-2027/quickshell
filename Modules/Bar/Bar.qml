import QtQuick
import Quickshell
import qs.Services
import qs.Modules.BarClassic as Classic

Item {
    id: root

    readonly property string edge: PersonalizationConfig.barPosition
    readonly property bool horizontal: edge === "top" || edge === "bottom"
    readonly property bool classic: PersonalizationConfig.barStyle === "classic"
    readonly property bool enabled: PersonalizationConfig.barEnabled

    // Changing orientation or style changes the Variants model. Quickshell
    // destroys the old topology before creating the new per-output surface,
    // so a mapped layer surface is never mutated into another kind.
    Variants {
        model: root.enabled && root.horizontal && !root.classic ? Quickshell.screens : []

        HorizontalBarWindow {
            required property var modelData
            screen: modelData
            edge: root.edge
        }
    }

    Variants {
        model: root.enabled && !root.horizontal && !root.classic ? Quickshell.screens : []

        VerticalBarWindow {
            required property var modelData
            screen: modelData
            edge: root.edge
        }
    }

    Variants {
        model: root.enabled && root.horizontal && root.classic ? Quickshell.screens : []

        Classic.HorizontalBarWindow {
            required property var modelData
            screen: modelData
            edge: root.edge
        }
    }

    Variants {
        model: root.enabled && !root.horizontal && root.classic ? Quickshell.screens : []

        Classic.VerticalBarWindow {
            required property var modelData
            screen: modelData
            edge: root.edge
        }
    }
}
