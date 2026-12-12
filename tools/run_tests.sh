#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${1:-godot}"

"$ROOT/tools/asset_free_ci_guard.sh"
for t in \
    res://tests/test_standalone_hy.gd \
    res://tests/test_slice_a_avg.gd; do
    echo "--- Running $t ---"
    timeout 30 "$GODOT_BIN" --headless --audio-driver Dummy --path "$ROOT" --script "$t"
done
