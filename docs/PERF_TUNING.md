# Performance tuning (smoother FPS with FSR 2)

## What changed

- **Upscaler preset** in Settings > Video: Off (native), Quality (FSR 2 at 67%), Balanced (59%), Performance (50%). Picking one sets the upscaler and render scale and saves them. "Preset default" keeps whatever the Quality preset (Low/Medium/High/Ultra) does.
- **High** now defaults to FSR 2 at 67% (was 77%). **Ultra** stays native.
- **TAA is switched off while FSR 2 is the active upscaler.** FSR 2 already does temporal anti-aliasing, so running both smeared the picture and cost GPU time. Other modes keep TAA.
- **Per-frame work trimmed:** the camera's teammate-exclusion list and the nameplate, waypoint and ping lookups of the player list now refresh at most every 0.25 s instead of every frame. Behaviour is the same; a player who just joined can take up to a quarter second to get a nameplate.
- **Shader warm-up** (`game/render/shader_warmup.gd`): when a level finishes building, one of each power effect and a few common materials are drawn for two frames, then removed. This moves shader compile hitches to loading. It does nothing in headless runs and tests.
- Godot 4.8 already has the shader cache (`rendering/shader_compiler/shader_cache/enabled`) and the pipeline cache (`rendering/rendering_device/pipeline_cache/enable`) switched on by default, so no project settings were changed.

## What you do

1. Double-click `tools\play.bat`.
2. Open Settings > Video.
3. Set **Upscaler preset** to Quality. If the game is still not smooth, try Balanced, then Performance. Lower presets are blurrier but faster.
4. Set **Max FPS** to your screen's refresh rate (for example 60 or 144). Steadier frame pacing feels smoother than an uncapped, jumpy number.
5. Turn **VSync** on if you see screen tearing; leave it off for lowest input delay.
6. To measure, close the game and double-click `tools\run_perf.bat`. When it finishes, read the average FPS and the slowest-frame numbers it prints (or the file it names). Run it once per preset and compare. Higher average FPS and a smaller slowest-frame time mean smoother play.

Note: the first time you enter a level after an update the game compiles shaders, so loading can take a few seconds longer. Later runs reuse the cache.

## About DLSS

Godot 4.8 has no built-in DLSS. FSR 2 is the upscaler the game uses.
