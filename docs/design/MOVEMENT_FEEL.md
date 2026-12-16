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
| `crouch_speed` | 1.2 m/s | Was 2.5; lets the real `crouch_walk` clip play at every crouch speed. |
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

Speed lines: `PlayerFeel.sprint_intensity_changed(k)` already exists for the HUD and DustFx puffs run while sprinting, so no new vfx was added. Landing squash on the crew node scale was removed in the human pass below (it read as rubber/lego); landings now bend the knees through `CrewPose`.

## Human pass: shoulder pop, run and jump (old / new / why)

Owner feedback: shoulder pops out while running, movement like a toy, jump stiff like lego.

**Shoulder pop, root cause (measured).** The crew rigs from `tools/blender/rig_meshy.py` have no clavicle weights, and the arm mask `ramp(sz+.115-z,.04)` skins the shoulder cap to `UpperArm` up to about 9 cm above the shoulder joint (hundreds of vertices per model with UpperArm weight > 0.25 at +3 to +9 cm). The `run` clip swings `UpperArm` from -55 to +29 degrees, so the top of the shoulder rotates around the joint and lifts off the torso. Measured with a skinning script (shoulder-cap vertices in the Chest frame vs rest, 16 run frames): showoff mean 2.5 cm / worst 10.4 cm, heavy 2.1 / 10.3, menace 1.8 / 6.7, professional 2.3 / 7.7. The upper-body lead and the crew lean/scale do not change it (lead 0 vs 0.7: identical numbers; the arms follow the chest). After the fix: showoff 0.9 / 5.1, heavy 0.8 / 5.5, menace 0.6 / 2.9, professional 0.8 / 3.4. The proper fix belongs in `rig_meshy.py` (lower that arm mask cap to about +0.04 and weight the shoulder bone); until then `CrewVisual.relax_shoulder_weights` moves most of that weight to Chest at load.

| Value | Old | New | Why |
|---|---|---|---|
| Upper-arm swing (`CrewPose.arm_swing` / `arm_swing_max`) | clip as authored (-55..+29 deg) | x0.62, capped 34 deg (0.3 when carrying, less in hard turns) | Shoulder pop; arms pump from the elbow instead. |
| Elbow bend while running (`elbow_bend`) | 49-58 deg | +26 deg | Runners keep elbows near 90 deg. |
| Arm tuck (`arm_tuck`) | none | 7 deg in | Arms swung out of the A-pose read as flailing from behind. |
| Shoulder-cap skin weights | UpperArm up to +9 cm above the joint | faded to 30 percent by +8 cm (inside the joint only), rest to Chest | Same; done once per mesh in the RenderingServer skin buffer. |
| Run bob (`CrewPose.bob`, `Gait.run_bob`) | clip dips hips 4.2 cm at stride extremes (a walk's bob) | clip dip undone, 2.8 cm low at mid-stance (scaled with speed) | Runner's centre of mass is lowest at mid-stance. |
| Pelvis sway (`pelvis_yaw` / `pelvis_roll`) | none | 6 / 2.5 deg with the stride | Hips swing with the legs. |
| Shoulder counter-rotation | clip twisted spine+chest WITH the pelvis (+12 deg) | chest set to -5 deg against the pelvis | Contralateral arm/shoulder swing. |
| Upper-body lead | 0.3/0.4/0.1/0.2 of lead on spine/chest/neck/head | same, each bone capped at 0.3 rad | Never folds one joint. |
| Low-speed run (`Gait.stride_amp`) | clip clamped at rate 0.6 below 3.3 m/s, feet skated | limb swing scaled toward rest below 3.3 m/s, smoothed | Stride length matches speed. |
| Forward lean (`lean_whole_body`) | 100 percent whole model from the feet | 35 percent whole model, 65 percent bent at the hips; head counters 60 percent | A body pivoting at the feet looked like a toy. |
| Landing (`land_spring_*`, `land_impulse_*`, `land_drop`, `land_torso`) | crew node squashed (scale y down to 0.78) | hips drop with two-bone leg IK (feet planted), torso bends; 5 / 10.5 / 24 m/s fall: 5.2 / 8.2 / 15.8 cm drop, peak at 0.083 s, settled 0.32-0.37 s, no rebound | Human compression, no rubber scale. |
| Jump push-off (`jump_push_time` / `jump_push_drop`) | 5 percent scale stretch | starts 13 cm crouched, legs extend over 0.07 s while the body already rises | Anticipation without delaying the jump. |
| Air pose (`Gait.air_clip_pos`) | `jump` clip by the clock, ended in the standing pose after 1.04 s | posed from vertical speed: 0.1 launch, 0.5 tuck at apex, 0.72 falling; torso leans in while rising, arms open up to `fall_arm_raise` 0.35 rad when falling | No stiff standing pose in long falls. |
| Apex hang (`MovementTuning.gravity_for`) | x0.65 only on the rising side | x0.65 within 1.8 m/s on both sides of the peak, only after a jump | The hang was cut in half by the fall multiplier. Held jump air time 0.675 -> 0.725 s, height unchanged. |
| Hard landing (`hard_land_speed` / `hard_land_slow`) | none | from 14 m/s fall, keep down to 80 percent of horizontal speed at 24 m/s | Weight on big drops; normal jumps (about 10.5 m/s) unaffected. |
| Step-up | body and model snapped up to 0.36 m in one tick | model eases up (`step_smooth_rate` 22 /s) | No pop on stairs. |
| `floor_constant_speed` | false | true | Same speed up and down ramps. |
| Crouch pose (`crouch_drop` / `crouch_torso`) | crew scale y x0.78 | hips 0.30 m down with knee IK, 0.35 rad forward | Reads as a crouch, not a squashed model. |

Everything above is visual only (CrewPose on the crew skeleton, `CrewVisual`/`PlayerFeel` on every peer from the replicated velocity), except `gravity_for`, the hard-landing slow, and `floor_constant_speed` (owner physics). Remote peers detect take-off from the replicated vertical speed. Before/after sheets: `/mnt/project-files/before_after/20261216_1623_*`.

## Locomotion clips (Quaternius UAL, CC0)

Source: Universal Animation Library 1 and 2 Standard by Quaternius, CC0 1.0, taken from the GitHub mirror `IAFahim/humanoid-clips` (`com.humanoid.clips/Models/UAL{1,2}_Standard.fbx`; its `LICENSE.md` states CC0 for the clips). Verification and quote: `game/assets/anims/CREDITS.md`. Retargeted per hero by `tools/anim/retarget_ual.gd` (world-space rotation deltas with a T-pose to A-pose reference swing per bone, hips scaled by hip height, ground clips offset so the lowest foot touches the floor, air clips never raise the hips) into `game/assets/anims/crew_locomotion_<hero>.res` (about 140 KB each). `CrewVisual.add_locomotion_clips` merges them into the model's animator at load; a clip of the same name in the glb wins. Side strips: `/mnt/project-files/before_after/20261216_1638_locomotion_clips_*`.

| Clip | UAL source | Loop | Length | Authored speed (showoff / heavy / menace / professional, m/s) | When |
|---|---|---|---|---|---|
| `walk` | Walk | yes | 1.33 s | 0.83 / 0.87 / 0.75 / 0.85 | 0.3 m/s up to the walk/jog split (2.1 to 2.5 m/s, below); rate up to `walk_rate_max` 2.4 |
| `jog` | Jog_Fwd | yes | 0.93 s | 5.10 / 5.28 / 4.44 / 5.16 | between the splits, rate down to `jog_rate_min` 0.55 (the 5 m/s "walk_speed" plays at rate about 1.0) |
| `sprint` | Sprint | yes | 0.67 s | 7.14 / 7.39 / 6.22 / 7.22 (jog stride per cycle; the clip's stance cannot be measured) | above sqrt(jog x sprint), about 6 m/s |
| `crouch_idle` | Crouch_Idle | yes | 2.93 s | - | crouched, below 0.3 m/s |
| `crouch_walk` | Crouch_Fwd | yes | 2.00 s | 0.46 / 0.41 / 0.32 / 0.41 | crouched, any speed up to 0.5 m/s past what `crouch_rate_max` 3.4 covers; `crouch_speed` 1.2 plays at rate 2.61 / 2.93 / 3.40 (clamped) / 2.93; `run` + procedural crouch only without the clip or when a crouch starts at sprint speed |
| `jump_start` | Jump_Start 0.07-0.80 s | no | 0.73 s | - | airborne, rising faster than 1 m/s |
| `fall` | Jump (air loop) | yes | 2.50 s | - | airborne otherwise |
| `land_hard` | Jump_Land 0-0.9 s | no | 0.90 s | - | landing after more than `land_clip_air_time` 0.75 s in the air below 3 m/s (cancelled above 2.5 m/s); shorter landings keep the procedural knee bend |
| `slide` | Slide (UAL2) | yes | 2.00 s | - | while sliding; PlayerFeel's 0.45 rad slide tilt is off when this clip exists |

Rate = speed / authored speed, clamped `rate_min` 0.7 .. `rate_max` 1.4 (walk up to 2.4, jog from 0.55, crouch_walk up to 3.4), 0.3 m/s hysteresis on every split (none on the first pick), `xfade_loco` 0.2 s between ground clips, `xfade_walk_jog` 0.3 s for walk <-> jog (`xfade_air` 0.1 s into air clips), gait phase carried between cyclic clips. On these clips CrewPose keeps the lean, turn lead, head counter, landing/push-off hip drop with leg IK and arm-raise; it drops the run-clip fixes (stride shortening, arm tuck, elbow pump, run bob, pelvis sway, shoulder counter) and keeps 85 percent of the arm swing capped at 45 degrees (was 62 percent / 34 for `run`) for the shoulder cap. While a crouch clip plays, PlayerFeel's crouch hip drop and torso bend fade out over 0.2 s; during `land_hard` its landing drop and torso bend are removed. `Player.crouching` is replicated (move_cfg, on change; NetGuard PROTOCOL 5) so remote peers pick the crouch clips.

Walk/jog hand-over (foot slide, `Gait.pick_ground`, `Gait.walk_jog_split`): walk plays to 2.4x its authored speed, jog from 0.55x, and the switch sits at the geometric mean of those two ground speeds so both clips are off by the same relative amount there. Foot slide = rate x authored / ground speed - 1 (computed from the real functions with the measured per-hero speeds; `run`-free, no library fallback assumed):

| m/s | showoff | heavy | menace | professional |
|---|---|---|---|---|
| split | 2.36 | 2.46 | 2.10 | 2.41 |
| 1.0 | walk r1.20, 0% | walk r1.15, 0% | walk r1.33, 0% | walk r1.18, 0% |
| 1.5 | walk r1.81, 0% | walk r1.72, 0% | walk r2.00, 0% | walk r1.76, 0% |
| 2.0 | walk r2.40, 0% | walk r2.30, 0% | walk r2.40, -10% | walk r2.35, 0% |
| 2.5 | jog r0.55, +12% | jog r0.55, +16% | jog r0.56, 0% | jog r0.55, +14% |
| 3.0 | jog r0.59, 0% | jog r0.57, 0% | jog r0.68, 0% | jog r0.58, 0% |
| 3.5 | jog r0.69, 0% | jog r0.66, 0% | jog r0.79, 0% | jog r0.68, 0% |
| 4.0 | jog r0.78, 0% | jog r0.76, 0% | jog r0.90, 0% | jog r0.78, 0% |
| crouch 1.2 | crouch_walk r2.61, 0% | r2.93, 0% | r3.40, -9% | r2.93, 0% |

Worst case 16 percent just past the split (before: no clip could reach 1.5 to 3.6 m/s, up to 40 percent). Walk at 2.4x is a 0.55 s cycle and jog at 0.55x a 1.7 s cycle, so the hand-over is also blended for 0.3 s. Not verified in live play: that walk and jog share foot-contact phase (the gait phase is carried over by normalised time), and how the 2.4x walk and 3x crouch look. Guards: `GuardPerception` hears raw ground speed (silent below `walk_noise_speed` 1.0, so crouching at 1.2 is still heard at the walking radius; a shrunk hero crouching below 1.0 is now silent), no code reads `crouch_speed`.

## Sprint reasons

`Player` emits `sprint_blocked(reason: StringName)` on the local (authority) player only: on the sprint press edge, and again at most every 1.5 s while the key stays held, only when sprint is held but not granted. Reasons (constants `Player.SPRINT_BLOCK_*`): `crouching`, `carrying` (solo or duo carry while `DifficultyRules.*_can_sprint` is false), `big_guy_suit`, `tutorial_gate` (level 00 Mug: carried item with `carry_mode` NONE and `speed_mult < 1`), `frozen` (knocked out, caged, rooted). `Player.sprint_block_text(reason)` returns the HUD line, for example `STAND UP TO SPRINT`, `CARRYING: NO SPRINT`, `HEAVY! NO SPRINT WHILE CARRYING`.

HUD hookup: after the local player spawns, `player.sprint_blocked.connect(func(r): chip.show_text(Player.sprint_block_text(r)))` and fade the chip out after about 1.2 s. Do not poll; the 1.5 s re-emit already keeps it visible while the key is held.

## Research notes

- Input buffer: about 0.12 s is the usual window; a jump pressed up to 0.12 s before landing still fires.
- Coyote time: commonly about 5 frames at 60 Hz (0.08 s); ours is now 0.08 s. Playtest to confirm it is not too strict.
- Camera: build it from separate modifiers (area, speed to distance/FOV, target focus, line-of-sight pull-in), each blended on its own rate, and player input always overrides any of them.

## Known gaps

- Sprint is silently dead while crouching, carrying (solo and duo carry can disable it via `DifficultyRules`), inside the Big Guy suit, behind the tutorial gate (the Mug in level 00 blocks sprint, `game/levels/level_00/tutorial_comms.gd`), and frozen (knocked out, caged, rooted). `Player.sprint_blocked` now reports why (see Sprint reasons); the HUD owner still needs to show it.
- Still missing (glbs and libraries): `knocked_out`, `get_up`, `start`, `stop`, `turn_180`, `land_soft`, `mantle` (GPT task 019, remainder). The UAL-based clips above cover walk/jog/sprint/crouch/jump/fall/hard landing/slide.
- `crouching` is replicated now; `crouch_amount` is not (only the procedural fast-crouch pose on remote peers lacks it).
- The ceiling case (camera pitched down under a 3.1 m ceiling) rendered with no visible before/after difference in my lab scene, so only the wall pair was saved.
