# Building the Windows game

Rebuild: `GODOT=/path/to/Godot_4.8 tools/export_windows.sh` (needs the 4.8.stable export templates installed). Output: `build/CAPERS-windows.zip` (CAPERS.exe with embedded pck + HOW_TO_PLAY.txt).
Preset: `game/export_presets.cfg`. CI: `.github/workflows/windows-build.yml` rebuilds the rolling "latest playtest" release on every push to the work branch.

## Play (3 steps)
1. Download and unzip CAPERS-windows.zip. 2. Double-click CAPERS.exe (SmartScreen: More info > Run anyway; the build is unsigned).
3. One player hosts, friends join by IP.

## Hosting / firewall
Port 7777. Allow CAPERS.exe through Windows Firewall when prompted. Friends outside your network need port 7777 forwarded, or use Tailscale and share the Tailscale IP.

## Self-update
The zip holds CAPERS.exe (engine, rarely changes), CAPERS.pck (the game) and PLAY.bat. PLAY.bat runs update.ps1, which compares version.txt with the release's and downloads only the new CAPERS.pck (~180 MB) before launching. The engine exe only needs re-downloading when Godot itself is upgraded. If offline, it starts the installed version. Everyone in a session must be on the same version.
