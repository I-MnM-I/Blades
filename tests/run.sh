#!/usr/bin/env bash
# Run the GUT test suite headlessly. Extra arguments go to GUT, e.g. -gtest=res://tests/test_x.gd
# Fails if any test fails, or if any script fails to load (GUT alone skips those silently).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Import once so class_name scripts are registered.
[ -d "$ROOT/.godot" ] || flatpak run org.godotengine.Godot --headless --path "$ROOT" --import >/dev/null 2>&1
OUT="$(mktemp)"
trap 'rm -f "$OUT"' EXIT
flatpak run org.godotengine.Godot --headless --path "$ROOT" -s res://addons/gut/gut_cmdln.gd \
  -gdir=res://tests -ginclude_subdirs -gprefix=test_ -gexit "$@" 2>&1 | tee "$OUT"
status=${PIPESTATUS[0]}
if grep -qE "SCRIPT ERROR|Failed to load script|Ignoring script" "$OUT"; then
  echo "TEST RUN FAILED: a script did not load (see SCRIPT ERROR above)"
  exit 1
fi
if grep -q "Nothing was run" "$OUT"; then
  echo "TEST RUN FAILED: nothing was run"
  exit 1
fi
exit "$status"
