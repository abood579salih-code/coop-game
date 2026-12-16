#!/bin/bash
# Re-shoot: look/shoot.sh [--only=preset] [--vfog]   (outputs to look/screenshots; ~1.5 min per preset on lavapipe)
cd "$(dirname "$0")/.."
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json timeout 1500 xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan --resolution 1600x900 res://look/preview_look.tscn -- --out="$PWD/look/screenshots" "$@" > /tmp/look_shoot.log 2>&1
grep -E "ERROR|look shots" /tmp/look_shoot.log | grep -v "ALSA\|alsa\|fontdata\|font\|ERR_CANT_OPEN"
