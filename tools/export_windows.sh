#!/usr/bin/env bash
# Builds build/CAPERS-windows.zip. Needs Godot 4.8 (GODOT env or on PATH) + 4.8.stable export templates.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
mkdir -p build/windows
"$GODOT" --headless --path game --import || true
"$GODOT" --headless --path game --export-release "Windows Desktop" ../build/windows/CAPERS.exe
cp tools/windows/PLAY.bat tools/windows/update.ps1 build/windows/
echo "${GITHUB_SHA:-$(git rev-parse HEAD)}" > build/windows/version.txt
cat > build/windows/HOW_TO_PLAY.txt <<'T'
Unzip, then double-click PLAY.bat. It updates the game by itself when a new version exists, then starts it.
Host: pick Host (port 7777). Friends: Join with the host's IP (or Tailscale IP).
Allow CAPERS.exe in Windows Firewall when asked. Not on the same network: forward port 7777 or use Tailscale.
T
(cd build/windows && rm -f ../CAPERS-windows.zip && zip -qr ../CAPERS-windows.zip .)
cp build/windows/CAPERS.pck build/windows/version.txt build/
ls -lh build/CAPERS-windows.zip build/CAPERS.pck
