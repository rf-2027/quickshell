pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common

// Modo Rendimiento: apaga las animaciones de la shell cuando el toggle de
// rf-perf-mode (dotfiles) está encendido. La fuente de verdad es el archivo
// ~/.local/state/rf-perf-mode/state (off | on-manual | on-auto); el shell lo
// relee en caliente vía FileView, así un keybind o la guardia térmica lo
// activan sin IPC explícito.
Singleton {
    id: root

    readonly property string stateDir: (Paths.absoluteEnvironment("XDG_STATE_HOME") || Paths.homeDir
                                        + "/.local/state") + "/rf-perf-mode"
    readonly property string filePath: stateDir + "/state"
    readonly property string binPath: Paths.binHome + "/rf-perf-mode"

    property bool enabled: false
    property bool automatic: false

    function setEnabled(value) {
        runner.command = [root.binPath, value ? "on" : "off"];
        runner.running = true;
    }

    function toggle() {
        root.setEnabled(!root.enabled);
    }

    FileView {
        id: stateFile

        path: root.filePath
        watchChanges: true
        blockLoading: true
        onFileChanged: stateFile.reload()
        onLoaded: {
            const text = stateFile.text().trim();
            root.enabled = text.startsWith("on");
            root.automatic = text === "on-auto";
        }
        onLoadFailed: {
            root.enabled = false;
            root.automatic = false;
        }
    }

    Process {
        id: runner
    }
}
