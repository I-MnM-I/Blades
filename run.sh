#!/usr/bin/env bash
# Start Blades. Extra arguments go to the app, e.g. ./run.sh --fullscreen
# --talk-name lets the sandboxed Godot start games on the host via flatpak-spawn.
ROOT="$(cd "$(dirname "$0")" && pwd)"
exec flatpak run --talk-name=org.freedesktop.Flatpak org.godotengine.Godot --path "$ROOT" -- "$@"
