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
| `sprint_accel` | 10.0 | Jog to sprint 0.30 s. |
| `turn_accel_mult` | 1.5 | Reversal about 0.26 s. |
| `turn_rate` | 10.0 rad/s | Facing smoothing. |
| `coyote_time` | 0.12 s | About 7 frames at 60 Hz. |
| `jump_buffer` | 0.12 s | |
| `air_accel` / `air_decel` | 35.0 / 6.0 | Momentum kept in the air. |
| `jump_velocity` / `gravity` | 9.0 / 26.0 | Fall gravity x1.4, cut-jump x2.2, apex x0.65. |
| `cam_follow_h` / `cam_follow_v` | 12.0 / 8.0 per s | Follow lag. |
| `cam_fov` / `cam_sprint_fov` | 70 / +8 | FOV kick eased in 0.35 s, out 0.5 s. |
| `cam_sprint_arm` | +0.4 m | Extra distance at full sprint. |

## Research notes

- Input buffer: about 0.12 s is the usual window; a jump pressed up to 0.12 s before landing still fires.
- Coyote time: commonly about 5 frames at 60 Hz (0.08 s); ours is 0.12 s (about 7 frames), a little more forgiving. Worth a playtest before shortening.
- Camera: build it from separate modifiers (area, speed to distance/FOV, target focus, line-of-sight pull-in), each blended on its own rate, and player input always overrides any of them.

## Known gaps

- Sprint is silently dead while crouching, carrying (solo and duo carry can disable it via `DifficultyRules`), inside the Big Guy suit, behind the tutorial gate (the Mug in level 00 blocks sprint, `game/levels/level_00/tutorial_comms.gd`), and frozen (knocked out, caged, rooted). Nothing on screen says why. HUD owner: add a blocked-sprint chip (see PR #47 review).
- Animation clips missing from all four crew glbs (`game/assets/models/crew/{showoff,heavy,menace,professional}.glb`). Checked with Godot: each has only `high_five`, `idle`, `jump`, `power_up`, `run`. `gait.gd` and `crew_visual.gd` look for these and fall back to `run` plus procedural lean: `walk`, `jog`, `sprint`, `fall`, `crouch_idle`, `crouch_walk`, `knocked_out`, `jump_start`, `land_soft`, `land_hard`, `stop`, `turn_180`, `slide`, `mantle`. Request for GPT (task 019): priority `walk`, `jog`, `sprint`, `fall`, `knocked_out`, then crouch pair, then the one-shots. Authored speeds expected: walk 1.6, jog 4.0, sprint 7.0 m/s (`MovementTuning` animation group).
- The ceiling case (camera pitched down under a 3.1 m ceiling) rendered with no visible before/after difference in my lab scene, so only the wall pair was saved.
