# CAPERS power VFX

Cosmetic effects for the 6 slice powers and the high-five. Everything lives in `game/vfx/`; nothing here touches gameplay, networking or other folders. Each peer plays effects locally when it sees a power fire (hook them where the behaviour already runs on every peer, e.g. after the host's RPC broadcast).

![preview](preview.png)

Preview: open `vfx/vfx_gallery.tscn` and press F6 (loops through every effect). Test: `godot --headless --path game -s vfx/test_vfx.gd` (exit 0 = pass).

## How to trigger each one

All effects extend `PowerVFX` (`vfx_base.gd`). One-shots free themselves; sustained effects stay until you free them.

| Power | Scene | Call |
|---|---|---|
| Shrink | `shrink_vfx.tscn` | `PowerVFX.spawn(SHRINK_FX, player, player.global_position).play(color)` on shrink AND on unshrink. While small: keep one as a child of the player and `set_active(true/false)` for a sparkle trail. |
| Grow | `grow_vfx.tscn` | `.play(color)` on grow (shockwave, dust, rocks). While giant: `stomp()` per footstep, or `set_active(true)` to auto-stomp every 0.45 s. |
| Stretch | `stretch_vfx.tscn` | Child of the player. `set_active(true)`, then `set_endpoints(shoulder_pos, hand_pos)` every frame (world space). `play(color)` on the snap/release (arm wobbles, "boing" at the hand). `set_active(false)` when the arm retracts. |
| Phase | `phase_vfx.tscn` | Child of the player at the feet. `set_active(true)` for the whole phase (ghost shell + wisps), `play(color)` for the whoosh when starting or passing a wall. Hide/fade the player mesh yourself. |
| Swap | `swap_vfx.tscn` | `SwapVFX.play_swap(get_tree().current_scene, pos_a, pos_b, color)`: poof at both ends + dotted arc. |
| Doodle | `doodle_vfx.tscn` | One node anywhere. `draw_in(mesh_instance)` when the object appears (crayon look, boiling outline, reveal), `erase(mesh_instance)` 0.6 s before it's freed (doodles last 10 s, so at 9.4 s). `play(color)` = scribble burst on the hand. |
| High-five fusion | `fusion_burst_vfx.tscn` | `FusionBurstVFX.play_fusion(parent, midpoint, color_a, color_b)` ("POW" starburst, two-colour confetti, shockwave). |
| High-five fail | same scene | `FusionBurstVFX.play_fail(parent, midpoint)` (grey puff + dizzy stars). |

`color` is the player's colour (`Mats.PALETTE[Mats.PLAYER_COLORS[i]]`) or the PowerDef `color`. Preload scenes once (`const SHRINK_FX := preload("res://vfx/shrink_vfx.tscn")`).

Every effect also emits `finished` when a one-shot ends.

## Performance budget (target: 100+ FPS, RTX 4060 laptop, 4 players)

- No lights, no shadows, no screen-space passes. All materials are unshaded; particles are billboards.
- Particle counts: Shrink 36+8 (+12 trail), Grow 22+8 (stomp 8), Stretch 14 (+3 crossed boing rings lasting 0.7 s, fade_start 0.8, arm radius 0.26 m, 0.42 m hand blob), Phase 24 (+16 wisps), Swap 24 + 18 multimesh dots, Doodle 16, Fusion 56+24. Worst realistic moment (4 players firing at once plus a fusion) is under ~400 live particles, a tiny fraction of what a 4060 handles at 100+ FPS.
- Shared billboard materials are cached (`PowerVFX.spark_material`), so effects batch well. Only rings, the starburst and the phase shell get their own material (they animate a uniform).
- Stress check: `godot --path game vfx/vfx_gallery.tscn -- --stress` runs 4 players' worth of effects every 0.25 s and prints FPS. Run it on the real laptop; it couldn't be measured here (the build machine has no GPU).

## Power glue (power_fx.gd), all peers, cosmetic only
- Grow shockwave: 6.5 m bright ring with a 0.65 s hold-then-fade (still visible 0.35 s after play) plus a 4 m dashed ring, dust puffs 1.1 m, rocks 0.3 m (same counts, 22 + 8). `burst_ring` takes thickness / fade_start / gain / trans.
- Grow: 0.12 s wind-up flash (`PowerVFX.windup`, dimmed: gain 0.9, 1.2 m, so it does not white out under the shockwave; shockwave gain 2.3 / 1.5), then shockwave + `stomp()` + `CameraShake.add_near` (full inside 6 m, zero past 20 m). While giant a `GrowStomp` timer child stomps dust every 0.45 s while moving (all peers) and shakes only the giant's own peer. Return to normal: smaller shake.
- Stretch: the arm stays for 0.65 s, hand shoots out in 0.12 s then follows the grabbed target (nearest player/`stretchable` to the end point) and the caster each frame, then `set_active(false)`.
- Swap: 0.12 s wind-up flash + ring at both ends (2 x 6 particles, `PowerVFX.windup`), then arc + poofs via `SwapVFX.play_swap` (visual only, the teleport is unchanged), light shake near either end. Shrink: sparkle trail child (+12 particles) while small. Phase: wind-up ring on enter (0.12 s; gold, 2.6 m, thickness 0.34, gain 3.6 so it reads at 9 m), then whoosh; whoosh on exit.
- Doodle: `DoodleWall` cells scribble away (`erase_group`) and are drawn back (`draw_in_group`); ladders draw in and erase 0.6 s before expiry.
- Fusion: wind-up ring at the midpoint, then POW + shake 0.15 s later; fail gets a small shake.
- Budget additions: windup 6 particles + 2 rings, stomp 8 (freed after 1.2 s), group crumbs one burst per door. Test: `godot --headless --path game -s res://vfx/test_power_fx.gd`.

## Files
- `vfx_base.gd` (`PowerVFX`): shared spawn/play/set_active API and helpers (ring, burst, particle factory).
- `*_vfx.gd` / `*_vfx.tscn`: one per effect.
- `shaders/`: `spark_add`/`spark_mix` (billboards), `ring` (shockwaves), `phase` (ghost shell), `rubber` (stretch arm), `scribble` (doodle crayon), `starburst` (fusion POW).
- `vfx_gallery.*`: preview + stress scene. `test_vfx.gd`: headless smoke test.
