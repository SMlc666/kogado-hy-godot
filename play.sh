#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
GAME_DIR="${1:-${KOGADO_SR_DIR:-}}"
GODOT_BIN="${GODOT_BIN:-godot}"

if [ ! -f "$ROOT/native/bin/linux/liburgal_native.so" ]; then
    echo "[play.sh] Native codec library missing; building now..."
    "$ROOT/native/build_linux.sh"
fi

if [ -n "$GAME_DIR" ]; then
    exec "$GODOT_BIN" --path "$ROOT" -- --game-dir="$GAME_DIR"
else
    exec "$GODOT_BIN" --path "$ROOT"
fi
