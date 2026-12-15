# Exporting a Windows build (owner only)

You need Godot 4.8 (same version the project uses) with export templates.

## One-time setup
1. Open `game/` in Godot.
2. **Editor > Manage Export Templates > Download and Install** (needs internet).
3. **Project > Export > Add... > Windows Desktop**.
4. Leave **Embed PCK** on for a single `.exe`. Name the output `CAPERS.exe`.
5. Save. This creates `game/export_presets.cfg` (commit it if you want the same setup elsewhere).

## Each release
1. In **Project > Export**, click **Export Project** and uncheck **Export With Debug** for a release build.
2. Save to a folder outside the repo, for example `build/CAPERS.exe`.
3. Zip `CAPERS.exe` (and any `.dll` or `.pck` next to it) as `CAPERS-windows.zip`.
4. Send the zip to friends. Everyone must run the same build.

## Command line (optional)
```
godot --headless --path game --export-release "Windows Desktop" ../build/CAPERS.exe
```
The preset name must match the one in `export_presets.cfg`.

Keep `build/` out of git. The Windows exe is unsigned, so friends will see a SmartScreen warning (see docs/PLAY_WITH_FRIENDS.md).
