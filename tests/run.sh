#!/usr/bin/env bash
# Run the GUT test suite headlessly. Extra arguments go to GUT, e.g. -gtest=res://tests/test_x.gd
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Import once so class_name scripts are registered.
[ -d "$ROOT/.godot" ] || flatpak run org.godotengine.Godot --headless --path "$ROOT" --import >/dev/null 2>&1
exec flatpak run org.godotengine.Godot --headless --path "$ROOT" -s res://addons/gut/gut_cmdln.gd \
  -gdir=res://tests -ginclude_subdirs -gprefix=test_ -gexit "$@"
