#!/usr/bin/env bash
# Renders the screenshot tour for a level with the real Forward+ renderer (software Vulkan here).
# Usage: tools/shots.sh <level> <out_dir> [WxH]   e.g. tools/shots.sh level_01 /tmp/shots 1600x900
# Extra Godot user args can follow after the size, e.g. --quality=low.
set -euo pipefail
LEVEL="${1:-level_01}"; OUT="${2:-/tmp/shots/$LEVEL}"; RES="${3:-1600x900}"; shift $(( $# < 3 ? $# : 3 ))
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$OUT"
export VK_ICD_FILENAMES="${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}"
timeout 900 xvfb-run -a -s "-screen 0 ${RES}x24" godot --path "$ROOT/game" --rendering-driver vulkan \
  --resolution "$RES" -- --host --port=$((19000 + RANDOM % 900)) --level="$LEVEL" --name=Shots \
  --shot-tour="$OUT" "$@" 2>&1 | grep -E "^shot |^perf |ERROR|SCRIPT" || true
