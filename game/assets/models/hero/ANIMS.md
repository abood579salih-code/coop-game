# Crew animation library

Rebuild from the repository root with Blender 4.5 in background mode using `-P tools/blender/make_hero_anims.py`. Requires the four crew GLBs. No mesh or texture is copied.

In Godot 4.8, instantiate hero_anims.glb and get its AnimationPlayer default library. Add it under a separate key such as kit on the crew model’s AnimationPlayer. The tracks target `CrewRig/Skeleton3D`. Set Animation.LOOP_LINEAR for the loops below. Use the hero-specific run, idle and victory when available. For shared clips on other builds, offset the Hips position keys by the difference from Showoff’s rest hip height on a duplicate animation.

All frames are inclusive, numbered from 1 at 30 fps. Loops repeat the starting pose at the last key. Run plays at 1× for 6 m/s along local −Z. Scale playback by speed divided by six. Right stance covers frames 1–4 and left stance covers 7–10.

| Clip | Frames | FPS | Loop |
|---|---|---|---|
| idle | 1–73 | 30 | Yes |
| run | 1–13 | 30 | Yes |
| sneak | 1–37 | 30 | Yes |
| jump | 1–25 | 30 | No |
| fall | 1–31 | 30 | Yes |
| land | 1–19 | 30 | No |
| carry_heavy_together | 1–49 | 30 | Yes |
| high_five | 1–25 | 30 | No |
| caught | 1–25 | 30 | No |
| holding_cell | 1–61 | 30 | Yes |
| victory | 1–49 | 30 | Yes |
| busted | 1–49 | 30 | No |
| idle_showoff | 1–73 | 30 | Yes |
| run_showoff | 1–13 | 30 | Yes |
| victory_showoff | 1–49 | 30 | Yes |
| idle_heavy | 1–73 | 30 | Yes |
| run_heavy | 1–13 | 30 | Yes |
| victory_heavy | 1–49 | 30 | Yes |
| idle_menace | 1–73 | 30 | Yes |
| run_menace | 1–13 | 30 | Yes |
| victory_menace | 1–49 | 30 | Yes |
| idle_professional | 1–73 | 30 | Yes |
| run_professional | 1–13 | 30 | Yes |
| victory_professional | 1–49 | 30 | Yes |
