#!/usr/bin/env python3
"""Idempotent patcher for custom Caelestia QML tweaks, invoked by pacman PostTransaction hook."""

from pathlib import Path
import re
import sys

BASE = Path("/etc/xdg/quickshell/caelestia")


def patch_status_icons() -> str:
    path = BASE / "modules/bar/components/StatusIcons.qml"
    if not path.exists():
        return "StatusIcons.qml: missing, skipped"
    src = path.read_text(encoding="utf-8")
    if 'Quickshell.execDetached(["pavucontrol"])' in src:
        return "StatusIcons.qml: already patched"

    anchor = "        spacing: 0\n\n        Repeater {"
    snippet = """        spacing: 0

        Item {
            property string name: "audio"

            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: Math.round(root.spacing / 2)
            implicitWidth: pavuIcon.implicitWidth
            implicitHeight: pavuIcon.implicitHeight

            StateLayer {
                anchors.fill: undefined
                anchors.centerIn: parent
                implicitWidth: pavuIcon.implicitWidth + Tokens.padding.small
                implicitHeight: pavuIcon.implicitHeight + Tokens.padding.small
                radius: Tokens.rounding.full
                onClicked: Quickshell.execDetached(["pavucontrol"])
            }

            MaterialIcon {
                id: pavuIcon
                anchors.centerIn: parent
                text: "tune"
                color: root.colour
                fontStyle: Tokens.font.icon.medium
                fill: 1
            }
        }

        Repeater {"""
    if anchor not in src:
        return "StatusIcons.qml: anchor not found, skipped"
    path.write_text(src.replace(anchor, snippet, 1), encoding="utf-8")
    return "StatusIcons.qml: patched"


def patch_audio_qml() -> str:
    path = BASE / "services/Audio.qml"
    if not path.exists():
        return "Audio.qml: missing, skipped"
    src = path.read_text(encoding="utf-8")
    if "function isPlaybackStream" in src:
        return "Audio.qml: already patched"

    changed = False

    if "property list<PwNode> streams:" not in src:
        anchor = "    property list<PwNode> sources: []\n"
        if anchor not in src:
            return "Audio.qml: sources property anchor not found, skipped"
        src = src.replace(anchor, anchor + "    property list<PwNode> streams: []\n", 1)
        changed = True

    if "function setStreamVolume" not in src:
        anchor = "    function refreshNodes(): void {"
        helpers = """    function setStreamVolume(stream: PwNode, newVolume: real): void {
        if (stream?.ready && stream?.audio) {
            stream.audio.muted = false;
            stream.audio.volume = Math.max(0, Math.min(GlobalConfig.services.maxVolume, newVolume));
        }
    }

    function setStreamMuted(stream: PwNode, muted: bool): void {
        if (stream?.ready && stream?.audio) {
            stream.audio.muted = muted;
        }
    }

    function getStreamVolume(stream: PwNode): real {
        return stream?.audio?.volume ?? 0;
    }

    function getStreamMuted(stream: PwNode): bool {
        return !!stream?.audio?.muted;
    }

    function isPlaybackStream(stream: PwNode): bool {
        if (!stream)
            return false;
        const props = stream.properties || ({});
        const isMonitor = props["stream.monitor"] === "true" || props["stream.monitor"] === true;
        const mediaClass = props["media.class"] || "";
        const appName = props["application.name"] || stream.name || "";
        return !isMonitor && mediaClass !== "Stream/Input/Audio" && appName !== "PulseAudio Volume Control";
    }

    function hasPlaybackStreams(): bool {
        for (let i = 0; i < streams.length; ++i) {
            if (isPlaybackStream(streams[i]))
                return true;
        }
        return false;
    }

    function getStreamName(stream: PwNode): string {
        if (!stream)
            return Tr.trCtx("Unknown", "unknown audio stream");
        // Try application name first, then description, then name
        return stream.properties["application.name"] || stream.description || stream.name || Tr.trCtx("Unknown application", "unknown application audio stream");
    }

    function refreshNodes(): void {"""
        if anchor not in src:
            return "Audio.qml: refreshNodes anchor not found, skipped"
        src = src.replace(anchor, helpers, 1)
        changed = True

    if "root.streams = newStreams;" not in src:
        old_refresh = """        const newSinks = [];
        const newSources = [];

        for (const node of Pipewire.nodes.values) {
            if (!node.isStream) {
                if (node.isSink)
                    newSinks.push(node);
                else if (node.audio)
                    newSources.push(node);
            }
        }

        root.sinks = newSinks;
        root.sources = newSources;"""
        new_refresh = """        const newSinks = [];
        const newSources = [];
        const newStreams = [];

        for (const node of Pipewire.nodes.values) {
            if (!node.isStream) {
                if (node.isSink)
                    newSinks.push(node);
                else if (node.audio)
                    newSources.push(node);
            } else if (node.audio) {
                newStreams.push(node);
            }
        }

        root.sinks = newSinks;
        root.sources = newSources;
        root.streams = newStreams;"""
        if old_refresh not in src:
            return "Audio.qml: refreshNodes body not matched, skipped"
        src = src.replace(old_refresh, new_refresh, 1)
        changed = True

    if "...root.streams" not in src:
        src = re.sub(
            r"objects:\s*\[([^\]]+)\]",
            lambda m: f"objects: [{m.group(1)}, ...root.streams]" if "...root.streams" not in m.group(1) else m.group(0),
            src,
            count=1,
        )
        changed = True

    if "function isPlaybackStream" not in src:
        anchor = "    function getStreamName(stream: PwNode): string {"
        playback_helpers = """    function isPlaybackStream(stream: PwNode): bool {
        if (!stream)
            return false;
        const props = stream.properties || ({});
        const isMonitor = props["stream.monitor"] === "true" || props["stream.monitor"] === true;
        const mediaClass = props["media.class"] || "";
        const appName = props["application.name"] || stream.name || "";
        return !isMonitor && mediaClass !== "Stream/Input/Audio" && appName !== "PulseAudio Volume Control";
    }

    function hasPlaybackStreams(): bool {
        for (let i = 0; i < streams.length; ++i) {
            if (isPlaybackStream(streams[i]))
                return true;
        }
        return false;
    }

    function getStreamName(stream: PwNode): string {"""
        if anchor in src:
            src = src.replace(anchor, playback_helpers, 1)
            changed = True

    if changed:
        path.write_text(src, encoding="utf-8")
        return "Audio.qml: patched"
    return "Audio.qml: no changes"


def patch_audio_popout() -> str:
    path = BASE / "modules/bar/popouts/AudioPopout.qml"
    if not path.exists():
        return "AudioPopout.qml: missing, skipped"
    src = path.read_text(encoding="utf-8")
    if "Audio.hasPlaybackStreams()" in src:
        return "AudioPopout.qml: already patched"

    anchor = """        IconTextButton {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.medium"""
    if anchor not in src:
        return "AudioPopout.qml: Open settings anchor not found, skipped"

    snippet = """        StyledText {
            visible: Audio.hasPlaybackStreams()
            Layout.topMargin: Tokens.spacing.medium
            text: Tr.tr("Applications")
            font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
        }

        Repeater {
            model: Audio.streams

            ColumnLayout {
                id: streamItem

                required property PwNode modelData

                visible: Audio.isPlaybackStream(streamItem.modelData)
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: Audio.getStreamName(streamItem.modelData) + " (" + (Audio.getStreamMuted(streamItem.modelData) ? Tr.tr("muted") : Math.round(Audio.getStreamVolume(streamItem.modelData) * 100) + "%") + ")"
                    font: Tokens.font.body.small
                }

                CustomMouseArea {
                    Layout.fillWidth: true
                    implicitHeight: Tokens.padding.medium * 2.5

                    onWheel: event => {
                        const cur = Audio.getStreamVolume(streamItem.modelData);
                        if (event.angleDelta.y > 0)
                            Audio.setStreamVolume(streamItem.modelData, cur + 0.05);
                        else if (event.angleDelta.y < 0)
                            Audio.setStreamVolume(streamItem.modelData, cur - 0.05);
                    }

                    StyledSlider {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        implicitHeight: parent.implicitHeight

                        value: Audio.getStreamVolume(streamItem.modelData)
                        onInteraction: value => Audio.setStreamVolume(streamItem.modelData, value)
                    }
                }
            }
        }

"""
    path.write_text(src.replace(anchor, snippet + anchor, 1), encoding="utf-8")
    return "AudioPopout.qml: patched"


def patch_gamemode() -> str:
    path = BASE / "daemons/GameMode.qml"
    if not path.exists():
        path = BASE / "services/GameMode.qml"
    if not path.exists():
        return "GameMode.qml: missing, skipped"
    src = path.read_text(encoding="utf-8")
    if "cache/gamemode_docker_ids" in src:
        return "GameMode.qml: already patched"

    a1 = "            root.applyGameMode();\n" if "            root.applyGameMode();\n" in src else "            setDynamicConfs();\n"
    a2 = '            Hypr.extras.message("reload");\n'
    if a1 not in src or a2 not in src:
        return "GameMode.qml: anchors not found, skipped"

    s1 = '            Quickshell.execDetached(["sh", "-c", "busctl --user call org.waywallen.waywallen.Daemon /org/waywallen/waywallen/Daemon org.waywallen.waywallen.Daemon1 Quit >/dev/null 2>&1 || pkill -f \'^/usr/bin/waywallen\' >/dev/null 2>&1 || true"]);\n'
    d1 = '            Quickshell.execDetached(["sh", "-c", "ids=$(docker ps -q 2>/dev/null); if [ -n \\"$ids\\" ]; then mkdir -p \\"$HOME/.cache\\" && printf \'%s\\\\n\' \\"$ids\\" > \\"$HOME/.cache/gamemode_docker_ids\\" && docker stop $ids >/dev/null 2>&1; else rm -f \\"$HOME/.cache/gamemode_docker_ids\\"; fi"]);\n'
    s2 = '            Quickshell.execDetached(["sh", "-c", "pgrep -f \'^/usr/bin/waywallen\' >/dev/null || /home/guillem/.local/bin/waywallen --no-ui"]);\n'
    d2 = '            Quickshell.execDetached(["sh", "-c", "if [ -s \\"$HOME/.cache/gamemode_docker_ids\\" ]; then ids=$(cat \\"$HOME/.cache/gamemode_docker_ids\\"); rm -f \\"$HOME/.cache/gamemode_docker_ids\\"; docker start $ids >/dev/null 2>&1; fi"]);\n'

    import re as _re
    src = _re.sub(r'.*gamemode_docker_ids.*\n', '', src)

    if "org.waywallen.waywallen.Daemon" not in src:
        src = src.replace(a1, a1 + s1 + d1, 1).replace(a2, a2 + s2 + d2, 1)
    else:
        src = src.replace(a1 + s1, a1 + s1 + d1, 1).replace(a2 + s2, a2 + s2 + d2, 1)
    path.write_text(src, encoding="utf-8")
    return f"{path.relative_to(BASE)}: patched"


def patch_bar_wrapper() -> str:
    path = BASE / "modules/bar/BarWrapper.qml"
    if not path.exists():
        return "BarWrapper.qml: missing, skipped"
    src = path.read_text(encoding="utf-8")
    if "effectivePersistent" in src:
        return "BarWrapper.qml: already patched"

    old_import = "import qs.utils\n"
    new_import = "import qs.services\nimport qs.utils\n"
    old_props = """    readonly property int exclusiveZone: !disabled && (Config.bar.persistent || screenState.bar) ? contentWidth : Config.border.thickness
    readonly property bool shouldBeVisible: !fullscreen && !disabled && (Config.bar.persistent || screenState.bar || isHovered)"""
    new_props = """    readonly property var monitor: Hypr.monitorFor(screen)
    readonly property bool hasOpenWindows: (monitor?.activeWorkspace?.toplevels?.values?.length ?? 0) > 0 || (monitor?.lastIpcObject?.specialWorkspace?.name ?? "") !== ""
    readonly property bool effectivePersistent: Config.bar.persistent && hasOpenWindows
    readonly property int exclusiveZone: !disabled && (effectivePersistent || screenState.bar) ? contentWidth : Config.border.thickness
    readonly property bool shouldBeVisible: !fullscreen && !disabled && (effectivePersistent || screenState.bar || isHovered)"""

    if old_import not in src or old_props not in src:
        return "BarWrapper.qml: anchors not found, skipped"

    if "import qs.services\n" not in src:
        src = src.replace(old_import, new_import, 1)
    src = src.replace(old_props, new_props, 1)
    path.write_text(src, encoding="utf-8")
    return "BarWrapper.qml: patched"


def patch_notifs_qml() -> str:
    path = BASE / "services/Notifs.qml"
    if not path.exists():
        return "Notifs.qml: missing, skipped"
    src = path.read_text(encoding="utf-8")
    if "function pruneNotifs" in src:
        return "Notifs.qml: already patched"

    anchor = "    property bool loaded\n"
    if anchor not in src:
        return "Notifs.qml: loaded anchor not found, skipped"

    prune_code = """    property bool loaded

    function pruneNotifs(): void {
        const now = Date.now();
        const maxAgeMs = 2 * 60 * 60 * 1000;
        const maxCount = 15;
        let kept = 0;
        for (const n of root.list.slice()) {
            if (n.closed)
                continue;
            const ageMs = now - (n.time instanceof Date ? n.time.getTime() : Number(n.time));
            if (ageMs > maxAgeMs || kept >= maxCount)
                n.close();
            else
                kept++;
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.pruneNotifs()
    }
"""
    src = src.replace(anchor, prune_code, 1)

    on_notif_anchor = "            root.list = [comp, ...root.list];\n"
    if on_notif_anchor in src:
        src = src.replace(on_notif_anchor, on_notif_anchor + "            Qt.callLater(root.pruneNotifs);\n", 1)

    path.write_text(src, encoding="utf-8")
    return "Notifs.qml: patched"


def patch_notification_click() -> str:
    path = BASE / "modules/notifications/Notification.qml"
    if not path.exists():
        return "Notification.qml: missing, skipped"
    src = path.read_text(encoding="utf-8")
    if "actions[0].invoke();\n            root.modelData.close();" in src:
        return "Notification.qml: already patched"

    anchor = """            const actions = root.modelData.actions;
            if (actions.length === 1)
                actions[0].invoke();"""
    replacement = """            const actions = root.modelData.actions;
            if (actions.length === 1)
                actions[0].invoke();
            root.modelData.close();"""
    if anchor not in src:
        return "Notification.qml: onClicked anchor not found, skipped"

    path.write_text(src.replace(anchor, replacement, 1), encoding="utf-8")
    return "Notification.qml: patched"


def main() -> int:
    results = [
        patch_status_icons(),
        patch_audio_qml(),
        patch_audio_popout(),
        patch_gamemode(),
        patch_bar_wrapper(),
        patch_notifs_qml(),
        patch_notification_click(),
    ]
    for r in results:
        print(f"[caelestia-patch] {r}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
