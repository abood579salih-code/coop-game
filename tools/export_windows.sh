#!/usr/bin/env bash
# Builds build/CAPERS-windows.zip. Needs Godot 4.8 (GODOT env or on PATH) + 4.8.stable export templates.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
mkdir -p build/windows
"$GODOT" --headless --path game --import || true
"$GODOT" --headless --path game --export-release "Windows Desktop" ../build/windows/CAPERS.exe
cat > build/windows/HOW_TO_PLAY.txt <<'T'
1. Unzip this folder anywhere. 2. Double-click CAPERS.exe.
3. Host: pick Host (port 7777). Friends: Join with your IP (or Tailscale IP).
Hosting needs Windows Firewall to allow CAPERS.exe (click Allow when asked) and UDP/TCP 7777 forwarded if not on the same network.
T
(cd build/windows && rm -f ../CAPERS-windows.zip && zip -qr ../CAPERS-windows.zip .)
ls -lh build/CAPERS-windows.zip
