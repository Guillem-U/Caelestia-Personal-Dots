#!/usr/bin/env python3
"""Sync Caelestia/wallust colors with waywallen and mute waywallen audio unless all monitors are empty."""

import json
import os
import shutil
import socket
import sqlite3
import subprocess
import threading
import time
import tomllib

CONFIG_PATH = os.path.expanduser("~/.config/waywallen/config.toml")
DB_PATH = os.path.expanduser("~/.local/share/waywallen/waywallen-v2.db")
ROFI_LINK = os.path.expanduser("~/.config/rofi/.current_wallpaper")
WALLPAPER_CURRENT = os.path.expanduser("~/.config/hypr/wallpaper_effects/.wallpaper_current")
VIDEO_PREVIEW_TMP = "/tmp/waywallen-scheme-preview.jpg"

WAYWALLEN_BINARIES = {"waywallen-video-renderer", "owe-scene", "owe-web", "waywallen"}
AUDIO_LOCK = threading.Lock()


def get_wallpaper_state(config_path: str) -> dict[str, str]:
    with open(config_path, "rb") as f:
        data = tomllib.load(f)

    state: dict[str, str] = {}
    global_wp = data.get("global", {}).get("last_wallpaper")
    if global_wp is not None:
        state["global"] = str(global_wp)

    for key, val in data.get("display", {}).items():
        if isinstance(val, dict) and val.get("last_wallpaper") is not None:
            state[f"display.{key}"] = str(val["last_wallpaper"])

    return state


def resolve_image_path(wallpaper_id: str) -> str | None:
    if not wallpaper_id or not os.path.exists(DB_PATH):
        return None

    try:
        conn = sqlite3.connect(f"file:{DB_PATH}?mode=ro", uri=True, timeout=2.0)
        cur = conn.cursor()
        cur.execute(
            """
            SELECT l.path, i.path, i.preview_path, i.type
            FROM item i
            JOIN library l ON i.library_id = l.id
            WHERE i.id = ?
            """,
            (int(wallpaper_id),),
        )
        row = cur.fetchone()
        conn.close()
    except Exception:
        return None

    if not row:
        return None

    lib_path, item_path, preview_path, item_type = row
    full_item = os.path.join(lib_path, item_path) if item_path else ""

    if item_type == "image" and full_item and os.path.isfile(full_item):
        return full_item

    if preview_path:
        full_preview = os.path.join(lib_path, preview_path)
        if os.path.isfile(full_preview):
            return full_preview

    if full_item and os.path.isfile(full_item) and shutil.which("ffmpeg"):
        try:
            res = subprocess.run(
                [
                    "ffmpeg",
                    "-y",
                    "-loglevel",
                    "error",
                    "-i",
                    full_item,
                    "-vframes",
                    "1",
                    "-q:v",
                    "2",
                    VIDEO_PREVIEW_TMP,
                ],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=10,
            )
            if res.returncode == 0 and os.path.isfile(VIDEO_PREVIEW_TMP):
                return VIDEO_PREVIEW_TMP
        except Exception:
            pass

    return None


def apply_theme(img_path: str) -> None:
    try:
        os.makedirs(os.path.dirname(ROFI_LINK), exist_ok=True)
        if os.path.lexists(ROFI_LINK):
            os.remove(ROFI_LINK)
        os.symlink(img_path, ROFI_LINK)
    except Exception:
        pass

    try:
        os.makedirs(os.path.dirname(WALLPAPER_CURRENT), exist_ok=True)
        shutil.copy2(img_path, WALLPAPER_CURRENT)
    except Exception:
        pass

    if shutil.which("caelestia"):
        subprocess.run(
            ["caelestia", "wallpaper", "-f", img_path],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )

    if shutil.which("wallust"):
        subprocess.run(
            ["wallust", "run", "-s", img_path],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )

    if shutil.which("hyprctl"):
        subprocess.run(
            ["hyprctl", "reload"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )


def pick_changed_id(prev: dict[str, str], curr: dict[str, str]) -> str | None:
    if curr.get("global") and curr.get("global") != prev.get("global"):
        return curr["global"]
    for key, val in curr.items():
        if key != "global" and val != prev.get(key):
            return val
    return None


def theme_watcher_loop() -> None:
    last_mtime: float | None = None
    last_state: dict[str, str] = {}
    last_synced_id: str | None = None

    while True:
        try:
            if os.path.exists(CONFIG_PATH):
                mtime = os.path.getmtime(CONFIG_PATH)
                if last_mtime is None or mtime != last_mtime:
                    curr_state = get_wallpaper_state(CONFIG_PATH)
                    if last_mtime is None:
                        target_id = curr_state.get("global")
                    else:
                        target_id = pick_changed_id(last_state, curr_state)

                    if target_id and target_id != last_synced_id:
                        img_path = resolve_image_path(target_id)
                        if img_path:
                            apply_theme(img_path)
                            last_synced_id = target_id

                    last_state = curr_state
                    last_mtime = mtime
        except Exception:
            pass

        time.sleep(0.5)


def are_all_monitors_clean() -> bool:
    try:
        mons_raw = subprocess.check_output(["/usr/bin/hyprctl", "-j", "monitors"], text=True, timeout=2)
        clients_raw = subprocess.check_output(["/usr/bin/hyprctl", "-j", "clients"], text=True, timeout=2)
        monitors = json.loads(mons_raw)
        clients = json.loads(clients_raw)
    except Exception:
        return False

    active_ws_ids: set[int] = set()
    open_specials: set[str] = set()
    for m in monitors:
        ws = m.get("activeWorkspace") or {}
        if isinstance(ws.get("id"), int):
            active_ws_ids.add(ws["id"])
        sw = m.get("specialWorkspace") or {}
        sw_name = sw.get("name") or ""
        if sw_name:
            open_specials.add(sw_name)

    for c in clients:
        if not c.get("mapped", False) or c.get("hidden", False):
            continue
        if c.get("pinned", False):
            return False
        c_ws = c.get("workspace") or {}
        c_ws_id = c_ws.get("id")
        c_ws_name = c_ws.get("name") or ""
        if isinstance(c_ws_id, int) and c_ws_id in active_ws_ids:
            return False
        if c_ws_name and c_ws_name in open_specials:
            return False

    return True


def sync_waywallen_audio() -> None:
    with AUDIO_LOCK:
        should_mute = not are_all_monitors_clean()
        try:
            out = subprocess.check_output(["pactl", "-f", "json", "list", "sink-inputs"], text=True, timeout=2)
            inputs = json.loads(out)
        except Exception:
            return

        mute_arg = "1" if should_mute else "0"
        for si in inputs:
            props = si.get("properties") or {}
            app_name = (props.get("application.name") or "").lower()
            bin_name = (props.get("application.process.binary") or "").lower()
            if "waywallen" in app_name or bin_name in WAYWALLEN_BINARIES:
                if bool(si.get("mute", False)) != should_mute:
                    subprocess.run(
                        ["pactl", "set-sink-input-mute", str(si["index"]), mute_arg],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                    )


def pactl_watcher_loop() -> None:
    while True:
        try:
            proc = subprocess.Popen(
                ["pactl", "subscribe"],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
            )
            assert proc.stdout is not None
            for line in proc.stdout:
                if "sink-input" in line and "'new'" in line:
                    sync_waywallen_audio()
            proc.wait()
        except Exception:
            pass
        time.sleep(1.0)


def hypr_audio_watcher_loop() -> None:
    sync_waywallen_audio()
    relevant_events = (
        "workspace>>",
        "workspacev2>>",
        "focusedmon>>",
        "focusedmonv2>>",
        "openwindow>>",
        "closewindow>>",
        "movewindow>>",
        "movewindowv2>>",
        "activespecial>>",
        "activespecialv2>>",
        "monitoradded>>",
        "monitorremoved>>",
        "pin>>",
    )

    while True:
        runtime_dir = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
        sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
        sock_path = os.path.join(runtime_dir, "hypr", sig, ".socket2.sock") if sig else ""

        if not sock_path or not os.path.exists(sock_path):
            time.sleep(1.0)
            continue

        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.connect(sock_path)
                buf = ""
                while True:
                    chunk = s.recv(4096)
                    if not chunk:
                        break
                    buf += chunk.decode("utf-8", errors="ignore")
                    while "\n" in buf:
                        line, buf = buf.split("\n", 1)
                        if line.startswith(relevant_events):
                            sync_waywallen_audio()
        except Exception:
            time.sleep(1.0)


def main() -> None:
    t_theme = threading.Thread(target=theme_watcher_loop, daemon=True)
    t_pactl = threading.Thread(target=pactl_watcher_loop, daemon=True)
    t_theme.start()
    t_pactl.start()
    hypr_audio_watcher_loop()


if __name__ == "__main__":
    main()
