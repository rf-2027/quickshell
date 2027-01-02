pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import qs.Services
import "../Common/functions/AudioDeviceIcon.js" as AudioDeviceIcon

Singleton {
    id: root

    readonly property bool ready: Pipewire.ready
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var audioNodes: Pipewire.nodes.values.filter(node => node && node.audio)
    readonly property var outputDevices: root.sortedNodes(root.audioNodes.filter(node => !node.isStream
                                                                                         && node.isSink))
    readonly property var inputDevices: root.sortedNodes(root.audioNodes.filter(node => !node.isStream &&
                                                                                        !node.isSink))
    readonly property var playbackStreams: root.playbackNodes(playbackTracker.linkGroups)
    readonly property bool available: root.ready && (root.outputDevices.length > 0
                                                     || root.inputDevices.length > 0)
    readonly property bool outputAvailable: root.sink !== null && root.sink !== undefined
    readonly property bool inputAvailable: root.source !== null && root.source !== undefined
    readonly property bool busy: false

    readonly property string sinkIconName: root.ready ? root.nodeIconName(root.sink) : "volume_off"
    readonly property bool isHeadphone: ["headphones", "headset_mic", "earbuds", "earbuds_2"].indexOf(
        root.sinkIconName) >= 0
    readonly property bool sinkMuted: root.nodeMuted(root.sink)
    readonly property real sinkVolume: root.nodeVolume(root.sink)
    readonly property bool sourceMuted: root.nodeMuted(root.source)
    readonly property real sourceVolume: root.nodeVolume(root.source)
    readonly property bool meetingModeActive: (root.outputAvailable || root.inputAvailable)
                                              && (!root.outputAvailable || root.sinkMuted)
                                              && (!root.inputAvailable || root.sourceMuted)
    readonly property string sinkName: root.nodeDisplayName(root.sink)
    readonly property string sourceName: root.nodeDisplayName(root.source)

    property string lastError: ""
    property var cardOutputRoutes: []
    property bool routesBusy: false

    signal operationFailed(string operation, string message)

    onSinkChanged: routeRefreshTimer.restart()
    onOutputDevicesChanged: routeRefreshTimer.restart()
    Component.onCompleted: root.refreshOutputRoutes()

    Timer {
        id: routeRefreshTimer
        interval: 250
        repeat: false
        onTriggered: root.refreshOutputRoutes()
    }

    Process {
        id: routesQueryProcess
        command: [
            "sh",
            "-c",
            "printf '{\"cards\":'; pactl -f json list cards 2>/dev/null || printf '[]'; printf ',\"sinks\":'; pactl -f json list sinks 2>/dev/null || printf '[]'; printf '}'"
        ]

        stdout: StdioCollector {
            onStreamFinished: root.parseOutputRoutes(this.text)
        }
    }

    Process {
        id: routeSwitchProcess

        onExited: exitCode => {
            root.routesBusy = false;
            if (exitCode !== 0)
                root.fail("select-output-route", qsTr("Failed to switch audio output"));
            routeRefreshTimer.restart();
        }
    }

    PwObjectTracker {
        // PwNode properties and audio controls are only valid while tracked.
        objects: root.audioNodes
    }

    PwNodeLinkTracker {
        id: playbackTracker
        node: root.sink
    }

    function fail(operation, message) {
        root.lastError = message;
        root.operationFailed(operation, message);
        return false;
    }

    function clearError() {
        root.lastError = "";
    }

    function sortedNodes(nodes) {
        return nodes.slice().sort((left, right) => root.nodeDisplayName(left).localeCompare(
                                                       root.nodeDisplayName(right)));
    }

    function playbackNodes(groups) {
        const streams = [];
        const seenIds = {};

        for (let index = 0; index < groups.length; index += 1) {
            const node = groups[index] ? groups[index].source : null;
            if (!node || !node.audio || !node.isStream)
                continue;

            const id = root.nodeId(node);
            if (seenIds[id])
                continue;

            seenIds[id] = true;
            streams.push(node);
        }

        return root.sortedNodes(streams);
    }

    function nodeId(node) {
        return node ? String(node.id) : "";
    }

    function sameNode(left, right) {
        return left && right && root.nodeId(left) === root.nodeId(right);
    }

    function nodeProperties(node) {
        return node && node.properties ? node.properties : ({});
    }

    function nodeDisplayName(node) {
        if (!node)
            return "";

        const properties = root.nodeProperties(node);
        return properties["application.name"] || node.description || node.nickname || node.name || qsTr(
                    "Unknown audio device");
    }

    function applicationDisplayName(node) {
        if (!node)
            return qsTr("Unknown application");

        const properties = root.nodeProperties(node);
        return properties["application.name"] || properties["application.process.binary"] || node.nickname
                || node.name || qsTr("Unknown application");
    }

    function nodeSupportingText(node) {
        if (!node)
            return "";

        const properties = root.nodeProperties(node);
        if (node.isStream) {
            const binary = properties["application.process.binary"] || properties["application.process.id"]
                  || "";
            const mediaName = properties["media.name"] || "";
            return binary && binary !== root.nodeDisplayName(node) ? binary : mediaName;
        }

        const profile = properties["device.profile.description"] || properties["device.product.name"] || "";
        if (profile && profile !== root.nodeDisplayName(node))
            return profile;
        if (node.name && node.name !== root.nodeDisplayName(node))
            return node.name;
        return node.isSink ? qsTr("Audio output device") : qsTr("Audio input device");
    }

    function nodeIconName(node) {
        if (!node)
            return "volume_off";

        if (node.isStream)
            return "music_note";
        if (!node.isSink)
            return "mic";
        return AudioDeviceIcon.outputIcon(root.nodeProperties(node), node.description, node.name);
    }

    function applicationIconSource(node) {
        if (!node)
            return "";

        const properties = root.nodeProperties(node);
        const rawIcon = properties["application.icon-name"] || properties["application.process.binary"] || "";
        const iconAliases = {
            "zen": "zen-browser",
            "zen-bin": "zen-browser",
            "zen-alpha": "zen-browser"
        };
        const icon = iconAliases[String(rawIcon).toLowerCase()] || rawIcon;
        if (!icon)
            return "";
        if (String(icon).startsWith("file://"))
            return String(icon);
        if (String(icon).startsWith("/"))
            return "file://" + icon;
        return "image://icon/" + icon;
    }

    function nodeVolume(node) {
        return node && node.audio ? Math.max(0, Math.min(1.5, node.audio.volume)) : 0;
    }

    function nodeMuted(node) {
        return node && node.audio ? node.audio.muted : false;
    }

    function isDefaultOutput(node) {
        return root.sameNode(node, root.sink);
    }

    function isDefaultInput(node) {
        return root.sameNode(node, root.source);
    }

    function resolveNode(node, candidates) {
        const id = root.nodeId(node);
        for (let index = 0; index < candidates.length; index += 1) {
            if (root.nodeId(candidates[index]) === id)
                return candidates[index];
        }
        return null;
    }

    function setDefaultOutput(node) {
        const currentNode = root.resolveNode(node, root.outputDevices);
        if (!currentNode)
            return root.fail("set-default-output", qsTr("The selected output device is no longer available"));

        root.clearError();
        Pipewire.preferredDefaultAudioSink = currentNode;
        return true;
    }

    function setDefaultInput(node) {
        const currentNode = root.resolveNode(node, root.inputDevices);
        if (!currentNode)
            return root.fail("set-default-input", qsTr("The selected input device is no longer available"));

        root.clearError();
        Pipewire.preferredDefaultAudioSource = currentNode;
        return true;
    }

    function setNodeVolume(node, volume) {
        if (!node || !node.audio)
            return root.fail("set-volume", qsTr("The audio object is no longer available"));

        const safeVolume = Math.max(0, Math.min(1.5, Number(volume)));
        if (isNaN(safeVolume))
            return root.fail("set-volume", qsTr("Invalid volume value"));

        root.clearError();
        node.audio.volume = safeVolume;
        if (node.audio.muted)
            node.audio.muted = false;
        return true;
    }

    function toggleNodeMute(node) {
        if (!node || !node.audio)
            return root.fail("toggle-mute", qsTr("The audio object is no longer available"));

        root.clearError();
        node.audio.muted = !node.audio.muted;
        return true;
    }

    function toggleSinkMute() {
        return root.toggleNodeMute(root.sink);
    }

    function setSinkVolume(volume) {
        return root.setNodeVolume(root.sink, volume);
    }

    function toggleSourceMute() {
        return root.toggleNodeMute(root.source);
    }

    function setSourceVolume(volume) {
        return root.setNodeVolume(root.source, volume);
    }

    function setMeetingMode(enabled) {
        if (!root.outputAvailable && !root.inputAvailable)
            return root.fail("meeting-mode", qsTr("No audio devices available"));

        const targetMuted = Boolean(enabled);
        root.clearError();
        if (root.sink && root.sink.audio)
            root.sink.audio.muted = targetMuted;
        if (root.source && root.source.audio)
            root.source.audio.muted = targetMuted;

        // Keep Mod+Shift+M (clavis-meeting-mode.sh) state file in sync.
        Quickshell.execDetached([
            "sh",
            "-c",
            targetMuted
                ? "touch \"${XDG_RUNTIME_DIR:-/tmp}/clavis-meeting-mode.state\""
                : "rm -f \"${XDG_RUNTIME_DIR:-/tmp}/clavis-meeting-mode.state\""
        ]);
        return true;
    }

    function toggleMeetingMode() {
        return root.setMeetingMode(!root.meetingModeActive);
    }

    function refreshOutputRoutes() {
        if (routesQueryProcess.running)
            return;
        routesQueryProcess.running = true;
    }

    function routeIconForPort(portType, portName) {
        const lowerType = String(portType || "").toLowerCase();
        const lowerName = String(portName || "").toLowerCase();
        if (lowerType === "hdmi" || lowerName.indexOf("hdmi") >= 0)
            return "tv";
        if (lowerType === "headphones" || lowerType === "headset" || lowerName.indexOf("headphone") >= 0)
            return "headphones";
        if (lowerType === "bluetooth" || lowerName.indexOf("bluez") >= 0)
            return "bluetooth_audio";
        if (lowerType === "speaker" || lowerName.indexOf("speaker") >= 0)
            return "speaker";
        return "volume_up";
    }

    function pickBestProfileForPort(cardProfiles, portProfileNames) {
        if (!cardProfiles || !portProfileNames || portProfileNames.length === 0)
            return "";

        let bestName = "";
        let bestScore = -1;
        for (let i = 0; i < portProfileNames.length; i += 1) {
            const name = portProfileNames[i];
            if (!name || name.indexOf("output:") < 0)
                continue;
            const info = cardProfiles[name];
            if (!info || info.available === false || (info.sinks || 0) <= 0)
                continue;

            let score = Number(info.priority || 0);
            if (name.indexOf("+input:") >= 0)
                score += 100000;
            if (name.indexOf("stereo") >= 0)
                score += 10000;
            if (score > bestScore) {
                bestScore = score;
                bestName = name;
            }
        }
        return bestName;
    }

    function parseOutputRoutes(rawText) {
        if (!rawText || !rawText.trim())
            return;

        let parsed;
        try {
            parsed = JSON.parse(rawText);
        } catch (err) {
            return;
        }

        const cards = Array.isArray(parsed.cards) ? parsed.cards : [];
        const sinks = Array.isArray(parsed.sinks) ? parsed.sinks : [];
        const sinkByCard = {};
        const defaultSinkName = root.sink && root.sink.name ? String(root.sink.name) : "";

        for (let s = 0; s < sinks.length; s += 1) {
            const sink = sinks[s];
            if (!sink || !sink.properties)
                continue;
            const cardName = sink.properties["device.name"] || "";
            if (cardName && (!sinkByCard[cardName] || sink.name === defaultSinkName))
                sinkByCard[cardName] = sink;
        }

        const routes = [];
        for (let c = 0; c < cards.length; c += 1) {
            const card = cards[c];
            if (!card || !card.ports || !card.profiles)
                continue;

            const cardName = String(card.name || "");
            const cardDesc = (card.properties && (card.properties["device.description"]
                                                  || card.properties["alsa.card_name"])) || cardName;
            const activeProfile = String(card.active_profile || "");
            const cardSink = sinkByCard[cardName] || null;
            const isDefaultCard = !defaultSinkName || (cardSink && cardSink.name === defaultSinkName);
            const portNames = Object.keys(card.ports);

            for (let p = 0; p < portNames.length; p += 1) {
                const portName = portNames[p];
                const port = card.ports[portName];
                if (!port)
                    continue;
                if (port.availability === "not available")
                    continue;
                if (portName.indexOf("input") >= 0 && portName.indexOf("output") < 0)
                    continue;

                const portProfiles = Array.isArray(port.profiles) ? port.profiles : [];
                const hasOutputProfile = portProfiles.some(pr => pr && pr.indexOf("output:") >= 0);
                if (!hasOutputProfile)
                    continue;

                const bestProfile = root.pickBestProfileForPort(card.profiles, portProfiles);
                if (!bestProfile)
                    continue;

                const profileMatches = portProfiles.indexOf(activeProfile) >= 0;
                const portMatches = !cardSink || !cardSink.active_port
                                    || cardSink.active_port === portName;
                const isActive = isDefaultCard && profileMatches && portMatches;

                const productName = port.properties && port.properties["device.product.name"]
                                    ? String(port.properties["device.product.name"]) : "";
                const portDesc = String(port.description || portName);
                const title = productName || portDesc;
                const supportingText = productName ? portDesc : cardDesc;

                routes.push({
                    "id": cardName + "::" + portName,
                    "cardName": cardName,
                    "portName": portName,
                    "profileName": bestProfile,
                    "cardActiveProfile": activeProfile,
                    "title": title,
                    "supportingText": supportingText,
                    "iconName": root.routeIconForPort(port.type, portName),
                    "priority": Number(port.priority || 0),
                    "active": isActive
                });
            }
        }

        routes.sort((a, b) => b.priority - a.priority || a.title.localeCompare(b.title));
        root.cardOutputRoutes = routes;
    }

    function hasRouteForSink(node) {
        if (!node || root.cardOutputRoutes.length === 0)
            return false;
        const props = root.nodeProperties(node);
        const cardName = String(props["device.name"] || "");
        if (!cardName)
            return false;
        return root.cardOutputRoutes.some(route => route.cardName === cardName);
    }

    function selectOutputRoute(route) {
        if (!route || !route.cardName || !route.profileName)
            return false;
        if (routeSwitchProcess.running)
            return false;

        root.clearError();
        root.routesBusy = true;
        routeSwitchProcess.command = [
            "sh",
            "-c",
            "card=\"$1\"; profile=\"$2\"; port=\"$3\"; cur=\"$4\"; "
            + "if [ \"$cur\" != \"$profile\" ]; then pactl set-card-profile \"$card\" \"$profile\" || exit 1; sleep 0.15; fi; "
            + "sink=\"$(pactl -f json list sinks 2>/dev/null | jq -r --arg c \"$card\" '.[] | select(.properties[\"device.name\"] == $c) | .name' | head -n 1)\"; "
            + "if [ -n \"$sink\" ]; then "
            + "pactl set-default-sink \"$sink\" >/dev/null 2>&1 || true; "
            + "pactl set-sink-port \"$sink\" \"$port\" >/dev/null 2>&1 || true; "
            + "fi",
            "sh",
            route.cardName,
            route.profileName,
            route.portName,
            route.cardActiveProfile || ""
        ];
        routeSwitchProcess.running = true;
        return true;
    }

    function openMixer() {
        ApplicationService.launchCommand(["pavucontrol"]);
    }
}
