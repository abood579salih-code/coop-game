Status: PARTLY DONE by Claude (2026-12-16). Do NOT redo these: `walk`, `jog`, `sprint`, `crouch_idle`, `crouch_walk`, `jump_start`, `fall`, `land_hard`, `slide` now come from Quaternius' Universal Animation Library (CC0), retargeted per hero into `game/assets/anims/crew_locomotion_<hero>.res` by `tools/anim/retarget_ual.gd` and merged into the animator at load (`CrewVisual.add_locomotion_clips`). Still open if you want to help: `start`, `stop`, `turn_180`, `land_soft`, `mantle`, `knocked_out`, `get_up` (code already picks them up by these names when they are in the glb), and per-hero personality variants. Clips you add to the glb win over the library ones of the same name.
Blocked by 030 (design refs first): use the Meshy GLB from the person if it exists; see 030 Follow-up.

# 019: Hero locomotion clips (smooth movement)

**Why:** the person says movement "looks very amateur and cheap". Today the heroes have only idle, run, jump, high_five and power_up, so walking, jogging and sprinting all look the same and stops are instant. Claude is building an AnimationTree blend space that matches playback rate to speed. It needs these clips.

**Read first:** `docs/CLAUDE_STATUS.md`, then `docs/UX_DIRECTION.md` section 5 (movement-feel targets) and `docs/crew/README.md` (your rig: 19 bones).

**Make:** add these clips to each of the four hero .glb files (heavy, menace, professional, showoff), on the existing skeleton with the same bone names. Each hero should move with its own personality.
- `walk` (about 1.6 m/s), `jog` (about 4 m/s), `sprint` (about 7 m/s). All are in-place loops (no root motion), with foot contacts at frames you list in the done note so Claude can match stride.
- `start` (0.25 s), `stop` (0.35 s, a skid or settle), `turn_180` (0.4 s).
- `jump_start`, `fall` (loop), `land_soft`, `land_hard`.
- `crouch_idle`, `crouch_walk` (loop), `slide`, `mantle` (1.0 s, climbs about 1.4 m).
- `knocked_out` (loop on the floor), `get_up`.

Keep the existing clips unchanged. Stay within the triangle and bone budgets in docs/crew/README.md.

**Output:** the updated `game/assets/models/crew/*.glb` plus `gpt-tasks/done/019.md`. The done note must list, for each clip: name, length, loop yes/no, speed in m/s, and the foot-contact frames. Open a PR into `claude/project-thread-ruot4w`.
