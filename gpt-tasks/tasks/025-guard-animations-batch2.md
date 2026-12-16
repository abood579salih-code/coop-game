Status: TODO

# 025: Guard animation batch 2 (patrol, alert, chase, search, stunned, catch)

**Why:** guards are being reworked for readable stealth (owner thread "Make level 1 guards and stealth readable"). Each state needs its own readable motion so players know what a guard is about to do. Task 011 made the guard model variants; this task animates them. Hero clips are task 019: follow exactly the same rig conventions (bone names, in-place loops with no root motion, foot-contact frames in the done note, no changes to existing clips).

**Read first:** `docs/CLAUDE_STATUS.md`, `docs/crew/README.md` (19-bone rig), `gpt-tasks/tasks/019-hero-locomotion-clips.md`, `gpt-tasks/tasks/011-guard-variants.md`, `game/ai/README.md` (states and timings: read only).

**Make** (on each guard variant from 011, same skeleton and bone names):
- `patrol_walk` (loop, about 1.4 m/s, relaxed, one hand on belt or flashlight)
- `alert` (about 0.6 s one-shot into a held pose: head snap, hand to radio) and `alert_hold` (loop)
- `chase_run` (loop, about 6 m/s, heavy, arms pumping)
- `search_look_around` (loop about 3 s: slow head sweep left and right, flashlight up and down)
- `stunned` (loop on the spot, dizzy sway) and `stun_recover` (0.5 s)
- `catch_grab` (0.8 s one-shot: lunge and grab at chest height; ends with the grabbed player attach point at the left hand bone)
- `idle_bored` (loop about 4 s, for guards who are standing post)

**Output (only these):** the updated guard glb files from task 011 under `game/assets/models/guards/` (existing clips unchanged), your script under `tools/blender/guards/`, and `gpt-tasks/done/025.md` listing for every clip: name, length, loop yes/no, speed in m/s, foot-contact frames. Do not edit `game/ai/`; Claude wires states to clip names.

**Done when (acceptance):** all 9 clips exist on every guard variant; names match the list exactly; loops are seamless (first and last frame match); each glb imports in Godot 4.8 with no error and still within the triangle budget from 011. Open a PR into `claude/project-thread-ruot4w`. If task 011 is not done yet, set this one to `Status: BLOCKED (needs 011)` and stop.
