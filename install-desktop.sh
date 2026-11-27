#!/usr/bin/env bash
# Adds Blades to your app menu, pointing at this folder.
ROOT="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$HOME/.local/share/applications"
sed "s|@ROOT@|$ROOT|g" "$ROOT/blades.desktop" > "$HOME/.local/share/applications/blades.desktop"
echo "Installed $HOME/.local/share/applications/blades.desktop"
