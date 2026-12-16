# Movement feel

Owner: thread "Make CAPERS movement feel smooth". Values live in `game/feel/movement_tuning.gd` (default instance `game/feel/movement_tuning.tres`); camera constants are in `game/player/player_camera.gd` and `game/player/player.tscn`. Before/after screenshots: `/mnt/project-files/before_after/20261216_1332_camera_wall_before.jpg` and `_after.jpg`.

## Camera tuning (commits faebb5e, 02f24a1; old = commit 6108410)

| Value | Old | New | Why |
|---|---|---|---|
| `Arm.spring_length` (player.tscn) | 4.5 | 3.2 | Shorter arm means fewer walls between head and camera in tight rooms. |
| Arm sphere radius (player.tscn `arm_shape`) | 0.25 | 0.35 | Wider probe so the near plane never touches a wall edge. |
| `WALL_MARGIN` (arm margin) | engine default | 0.3 | Camera stops 0.3 m off the wall. |
| `HEAD_CLEARANCE` | none | 0.25 | Second ray head -> camera; camera stops 0.25 m in front of a wall that cuts the line of sight. |
| `MIN_ARM` | none | 0.3 | Never collapse the camera into the head. |
| `PULL_IN_RATE` / `RELEASE_RATE` | none | 30 / 4 per s | Pull in almost instantly (never show the wall), release slowly (no pop-out). |
| Ceiling check (`CEIL_RAY` / `CEIL_MARGIN`) | none | 0.5 m / 0.3 m | Pivot is lowered to stay 0.3 m under a ceiling. |
| Model fade (`CameraClip.fade_alpha`) | none | opaque at 1.4 m, hidden at 0.7 m | When the camera is close the own model fades instead of filling the screen. |
| Teammates | pushed the arm | excluded from arm and rays | A friend walking past no longer yanks the camera. |

Pure math is covered by `game/tests/test_camera_clip.gd`.

## Locomotion values (read from `movement_tuning.gd`)

| Value | Current | Note |
|---|---|---|
| `walk_speed` | 5.0 m/s | The "jog". |
| `sprint_speed` | 8.0 m/s | |
| `crouch_speed` | 2.5 m/s | |
| `ground_accel` | 26.0 | 0 to jog about 0.19 s. |
| `ground_decel` | 28.0 | Jog to stop about 0.18 s. |
| `sprint_accel` | 16.0 | Jog to sprint about 0.19 s. |
| `turn_accel_mult` | 1.5 | Reversal about 0.26 s. |
| `turn_rate` | 10.0 rad/s | Facing smoothing. |
| `coyote_time` | 0.08 s | About 5 frames at 60 Hz. |
| `jump_buffer` | 0.12 s | |
| `air_accel` / `air_decel` | 16.0 / 6.0 | Momentum kept in the air. |
| `jump_velocity` / `gravity` | 9.0 / 26.0 | Fall gravity x1.4, cut-jump x2.2, apex x0.65. |
| `cam_follow_h` / `cam_follow_v` | 12.0 / 8.0 per s | Follow lag. |
| `cam_fov` / `cam_sprint_fov` | 70 / +10 | FOV kick eased in 0.18 s, out 0.40 s. |
| `cam_sprint_arm` | +0.4 m | Extra distance at full sprint. |

## Locomotion tuning pass (old / new / why)

| Value | Old | New | Why |
|---|---|---|---|
| `coyote_time` | 0.12 | 0.08 | About 5 frames, the usual window. Player.gd slide-cancel in the air now uses `coyote_time - 0.04` so it still triggers after 0.04 s airborne. |
| `jump_buffer` | 0.12 | 0.12 | Kept. |
| `sprint_accel` | 10.0 | 8.6 | Jog to sprint 0.30 s to 0.35 s. |
| `cam_sprint_fov` | +8 | +9 | Within the 8 to 10 kick asked for. |
| `ground_accel` / `ground_decel` | 26 / 28 | unchanged | Already 0.19 s to jog and decel >= accel (0.18 s stop), so no ice slide. |
| `run_rate_min` / `run_rate_max` | 0.3 / 1.5 | 0.6 / 1.4 | The fallback `run` clip plays at speed / `run_clip_speed` (5.5), clamped to 0.6..1.4 (`feel/gait.gd`). Cross-fade stays `xfade_loco` 0.2 s. |

## Director pass (old / new / why)

| Value | Old | New | Why |
|---|---|---|---|
| `sprint_accel` | 8.6 | 16.0 | DIRECTOR_PLAN 1.3: 5 to 8 m/s in 0.19 s so sprint reads as an instant payoff. |
| `cam_sprint_fov` | +9 | +10 | Director target. |
| `cam_fov_in` / `cam_fov_out` | 0.35 / 0.5 s | 0.18 / 0.40 s | Kick lands with the speed ramp; release stays slower than the attack. |
| `air_accel` | 35.0 | 16.0 | Less mid-air steering snap; `air_decel` 6.0 unchanged. |
| Camera `h_offset` / `shoulder` | 0.7 | 0.55 | Player sits closer to screen centre (player.tscn Camera, player_camera.gd). |
| `cam_bob_walk` / `cam_bob_sprint` | 0.012 / 0.032 | 0.004 / 0.0107 | One third: the bounce belongs to the character, not the camera. |

Speed lines: `PlayerFeel.sprint_intensity_changed(k)` already exists for the HUD and DustFx puffs run while sprinting, so no new vfx was added. Landing squash already exists in `PlayerFeel._process` (a spring on the crew node scale, impulse scaled by fall speed, capped by `land_squash_max` 0.22); the collider is untouched.

## Sprint reasons

`Player` emits `sprint_blocked(reason: StringName)` on the local (authority) player only: on the sprint press edge, and again at most every 1.5 s while the key stays held, only when sprint is held but not granted. Reasons (constants `Player.SPRINT_BLOCK_*`): `crouching`, `carrying` (solo or duo carry while `DifficultyRules.*_can_sprint` is false), `big_guy_suit`, `tutorial_gate` (level 00 Mug: carried item with `carry_mode` NONE and `speed_mult < 1`), `frozen` (knocked out, caged, rooted). `Player.sprint_block_text(reason)` returns the HUD line, for example `STAND UP TO SPRINT`, `CARRYING: NO SPRINT`, `HEAVY! NO SPRINT WHILE CARRYING`.

HUD hookup: after the local player spawns, `player.sprint_blocked.connect(func(r): chip.show_text(Player.sprint_block_text(r)))` and fade the chip out after about 1.2 s. Do not poll; the 1.5 s re-emit already keeps it visible while the key is held.

## Research notes

- Input buffer: about 0.12 s is the usual window; a jump pressed up to 0.12 s before landing still fires.
- Coyote time: commonly about 5 frames at 60 Hz (0.08 s); ours is now 0.08 s. Playtest to confirm it is not too strict.
- Camera: build it from separate modifiers (area, speed to distance/FOV, target focus, line-of-sight pull-in), each blended on its own rate, and player input always overrides any of them.

## Known gaps

- Sprint is silently dead while crouching, carrying (solo and duo carry can disable it via `DifficultyRules`), inside the Big Guy suit, behind the tutorial gate (the Mug in level 00 blocks sprint, `game/levels/level_00/tutorial_comms.gd`), and frozen (knocked out, caged, rooted). `Player.sprint_blocked` now reports why (see Sprint reasons); the HUD owner still needs to show it.
- Animation clips missing from all four crew glbs (`game/assets/models/crew/{showoff,heavy,menace,professional}.glb`). Checked with Godot: each has only `high_five`, `idle`, `jump`, `power_up`, `run`. `gait.gd` and `crew_visual.gd` look for these and fall back to `run` plus procedural lean: `walk`, `jog`, `sprint`, `fall`, `crouch_idle`, `crouch_walk`, `knocked_out`, `jump_start`, `land_soft`, `land_hard`, `stop`, `turn_180`, `slide`, `mantle`. Request for GPT (task 019): priority `walk`, `jog`, `sprint`, `fall`, `knocked_out`, then crouch pair, then the one-shots. Authored speeds expected: walk 1.6, jog 4.0, sprint 7.0 m/s (`MovementTuning` animation group).
- The ceiling case (camera pitched down under a 3.1 m ceiling) rendered with no visible before/after difference in my lab scene, so only the wall pair was saved.
