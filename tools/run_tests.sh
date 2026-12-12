#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${1:-godot}"

"$ROOT/tools/asset_free_ci_guard.sh"
for t in \
    res://tests/test_standalone_hy.gd \
    res://tests/test_slice_a_avg.gd \
    res://tests/test_slice_b_musicu.gd \
    res://tests/test_slice_c_system_ui.gd \
    res://tests/test_slice_d_map_extra.gd \
    res://tests/test_slice_e_effects_audio.gd \
    res://tests/test_slice_f_streaming_ending_sys.gd \
    res://tests/test_slice_g_mpeg1_srop.gd; do
    echo "--- Running $t ---"
    timeout 30 "$GODOT_BIN" --headless --audio-driver Dummy --path "$ROOT" --script "$t"
done
