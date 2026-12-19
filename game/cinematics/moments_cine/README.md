# Signature cinematics (`res://cinematics/moments_cine/`)

Five self-contained cinematic MOMENTS: camera, time scale and staging. Each draws its own title card (`CineKit.TitleCard`: navy plate, gold border, Bangers, CAPERS theme) when it calls `say()`, and still emits `caption(text)` for loggers. The game's caption box is hidden while a cinematic plays.

Every scene is a `CineMoment` (`cine_moment.gd`):

```gdscript
const VAN := preload("res://cinematics/moments_cine/van_arrival.tscn")
var c: CineMoment = VAN.instantiate()
add_child(c)
c.caption.connect(func(text): ...)        # optional (the card is drawn by the cinematic itself)
c.finished.connect(c.queue_free)
c.play({"origin": $Marker})               # no targets = its own small stage
```

- `play(targets := {})`, `skip()`, `prepare(targets)` + `seek(t)` (scrub), signals `finished`, `caption(text)`.
- It makes its own `Camera3D` current and gives the view back to the camera that was current (`restore_camera`, export, default on).
- Space/Enter/Esc skips (`skippable`, or `targets.skippable = false`).
- Exports: `letterbox` (bars, on), `film_grain` (off), `hide_on_finish` (on), `use_engine_time_scale` (on), `hide_game_ui` (on), `safe_camera` (on), `search_level` (van_arrival only).
- `targets.origin` (Node3D / Transform3D / Vector3) places it in the level and turns its own backdrop, sky and fill lights off, so the level is the set. Add `"stage": true` to keep the stand-alone set (a pocket stage somewhere out of sight).
- The crew in shot are cinematic doubles (the four GLBs, posed by `CineKit.Actor`), not the players. Hide or ignore the real players while it runs.

A cinematic is a function of its clock: `_shot(t)` places everything for time t, and a Tween drives the clock. That is why skip, scrub and frame-exact stills work.


## Staging, HUD and the lens (what makes it safe to play inside a real level)
**Staging** (`cine_stage.gd`). With no `targets.origin`, `prepare()` asks `CineStage.choose()` where to play, and sets `stage_mode`:
- `&"level"`: `van_arrival` only. It samples candidate spots around the level's `SpawnPoints` and the players (rings of 0 to 32 m, 8 headings each, nearest first) and takes the first whose footprint is clear in `PhysicsDirectSpaceState3D`: box shapes for the 8 m line-up (5 m high) and the van's lane and parking spot, flat ground under the corners (ground ray), sphere clearance and ray lines for every lens position, open sky overhead, and a building within 4.5 to 45 m behind the van. The real level is the set (`standalone == false`), the van drives in over 18 m.
- `&"anchor"`: an authored spot from `anchors.json` (see Anchors below): wins over the search and the isolated stage.
- `&"isolated"`: nothing fits (tight annex, interior): the cinematic builds its own street, museum and sky 500 m above the level (`CineSets.street`), and the level's directional lights are switched off meanwhile. The other four cinematics always go isolated when a level is loaded and no `origin` is given.
- `&"preview"`: no collider anywhere (the previews, `test_cines`): plays in place as before.
- `&"supplied"`: the caller gave `origin`; the caller vouches for the space, the lens is still kept clear.
`stage_spec()` (override per cinematic) lists the footprint. `_place_lineup()` puts the heroes on the real ground (ground ray) and nudges each sideways until a capsule fits, they are 1.3 m apart and 1.5 m from the parked van. The crew leaves the sliding door already 0.78 m outside the body, so no actor AABB meets the van.

**HUD.** While playing, `UiHider` hides every visible CanvasLayer below layer 35 that is not the cinematic's own, the fade or the front end (HUD, prompts, objective card, waypoint, nameplates, caption box, level HUDs, power tiles), and restores each one on finish, skip or when freed. The pause menu (35) and the cold open (40) are left alone. The letterbox therefore covers nothing.

**Safe camera.** After every `_shot`, `CineMoment` calls `CineKit.safe_camera_pos(target, desired, ignore, world, avoid)`: from the shot's look-at target (`CineKit.look` records it) it pulls the lens back along the line until a ray and three offset rays see 0.4 m of air, and keeps it out of the van's and visible crew members' AABBs (`cam_avoid()`). It applies to all five cinematics, in a level or not.

**Look.** `CineVan` is modelled in `cine_van.gd` (about 1.5k triangles): bevelled shell, clear-coated paint, tinted reflective glass, wheel arches with four wheels that roll with the van's travel, mirrors, roof rack, headlamps, tail lamps, a sliding side door. Rain is soft streaks with depth plus splash rings on the ground (`CineKit.Rain`).

## Anchors (`anchors.json`): play it in the real street
A cinematic without an `origin` first asks `CineStage.anchor_for(Game.level_name, anchor_id())`. When `anchors.json` has an anchor for the level, `prepare()` places the cinematic exactly there: `stage_mode == &"anchor"`, `standalone == false`, no search, no isolated stage, no level light muted (`stage_mode` order: supplied origin, anchor, level search, isolated, preview). The lens safety still runs as a backstop, now also against the decor AABBs near the anchor (`CineStage.decor_near`: MultiMesh trees/lamps/bollards, small meshes, the shop-row trim). Levels without an anchor keep the old search and the isolated stage. `targets.anchor = false` or `use_anchor = false` skips the lookup.

```json
{"level_01": [{
  "id": "van_arrival",                 // CineMoment.anchor_id(): van_arrival, vault_reveal, collapse, escape, highfive_fusion
  "position": [16.5, 0.0, 52.4],       // world ground point at the middle of the hero line-up
  "heading_deg": 180.0,                // yaw of the cinematic frame: its local +Z points to (sin h, 0, cos h); 0 = world +Z, 90 = +X, 180 = -Z
  "drive_m": 18.0,                     // optional, van run-up (default 18); the van drives along local -X, the camera shoots from local -Z
  "cam_scale": 1.0, "fov_add": 0.0,    // optional, tight sites: shrink the -Z lens distances, widen the lens
  "notes": "free text",
  "keep_clear": [{"name": "..", "center": [x,y,z], "size": [x,y,z], "yaw_deg": 180.0}]
}]}
```
`heading_deg` for van_arrival: the heroes stand between the camera and the van, the van stands between the heroes and the building, so `heading` points from the line-up to the building behind the van (level_01: museum to the north, -Z, heading 180). The van drives in along local -X, i.e. along world `(-cos h, 0, sin h)` (level_01: east).

**Authoring a new anchor**
1. Find open ground: `anchor_probe.tscn -- --level=<id> --scan --box=xmin,xmax,zmin,zmax [--h=180]` (windowed, or headless for colliders only) lists the spots whose van lane (6 x 3 m, run-up), line-up (8 m) and lens spheres are clear of static collision and decor AABBs, ranked by number of blockers (`--map` prints a top-down collision map, `--big` lists big meshes).
2. Add the entry, then run `level_cine.tscn -- --test --level=<id>`: it asserts the anchor path, no isolated stage, no search, no muted level light, at most 3 added shadowless lights, and that van, crew and lens never touch level collision or decor AABBs (every 0.1 s). Adjust position, `drive_m`, `cam_scale`, `fov_add` until PASS, then shoot stills (`--out=`) and look.
3. Whatever blocks you and cannot move: do not edit the dressers (the props thread owns them). List the boxes in `keep_clear` (world coordinates) and mirror them in `docs/CINE_KEEP_CLEAR.md`; the test checks the boxes are empty today.

Extra anchor keys the cinematics read: `door_node`, `prize_node`, `prize_lift`, `door_c`, `door_half_width` (vault_reveal); `wall_distance`, `ceiling`, `half_width`, `back_m` (collapse); `door` [local x,y,z], `crew_lane`/`crew_spread`, `run_time`, `drive_scale`, `crane_x`, `look_lead` (escape); `flexible: true` (highfive_fusion); `hide_nodes` (level nodes hidden while a stand-in plays, by name or `parent/child`, restored on finish/skip/free: the level's GetawayTruck, the vault gate) and `hide_groups` (default `["guard_agents", "players"]`, nodes within 40 m are hidden and restored: the doubles stand in for them).

**Keep-clear rule.** Every box in `keep_clear` must stay free of colliders and decor meshes. Dressers read them with `CineStage.keep_clear_boxes(anchor["data"])` or straight from the JSON and treat them like `avoid_rects`. Currently authored (`docs/CINE_KEEP_CLEAR.md`): level_01 `van_arrival` (16.5, 0, 52.4), `vault_reveal` (52, 6, 7), `collapse` (43.5, 0, 7.8), `escape` (67.45, 0, 46.5), flexible `highfive_fusion`; level_00 `van_arrival` (62, 0, 42.4) and flexible `highfive_fusion`.

## Hookup, one line each

| Cinematic | Length | Play it on | Line |
|---|---|---|---|
| `van_arrival.tscn` | 7.6 s | level start, `Game.phase == Game.Phase.RIDE_IN` (before the players get control) | `c.play({})` (what `CineHooks.play_van()` does: it finds its own spot, see Staging) or `c.play({"origin": lineup_marker, "crew": [2, 0, 1, 3]})`: the camera shoots the line-up from local -Z, the van stops 3.9 m behind it (+Z) with the building behind the van. Emits `caption("OPENING NIGHT")` at 6.35 s. |
| `vault_reveal.tscn` | 7.0 s | right after the level opens the vault gate (`level.set_gate_open("vault_door", true)`), before `Game.phase_changed` to `GETAWAY` | `c.play({})`. In level_01 the anchor finds `Gate_vault_door` and `VaultPrize` by name, hides the gate for the shot (a stand-in slab swings open) and films the real prize where it stands. `play({"origin": xf, "stage": false, "door_node": d, "prize_node": p})` still works for another level; `play({"prize_node": p})` = isolated stage. |
| `collapse_cine.tscn` | 5.6 s | `Game.phase_changed` to `LOST` with `Game.lost_reason == "collapsed"` (or as a sting when `collapse_time_left` runs low) | `c.play({})` (what `CineHooks` does): level_01 plays in the Atrium of Me, 3 shadowless lights, level lights untouched. Emits `caption("RUN!")`. Other levels: `c.play({"origin": floor_marker, "wall_distance": 9.0, "ceiling": 7.0})`. |
| `escape_cine.tscn` | 8.0 s clock, about 10.5 s real | `Game.phase_changed` to `WON`, before the results from `Game.run_summary_ready` | `c.play({})` (what `CineHooks` does): level_01 plays at the front door, the doubles' van stands where the getaway truck ride ends (`GetawayTruck` hidden meanwhile). Emits `caption("TO BE CONTINUED?")` at 6.5 s. Elsewhere: `c.play({"origin": van_marker, "door": exit_door})` (local +X is the way out, -Z the building). |
| `highfive_fusion_cine.tscn` | 3.3 s clock, about 8 s real | `PowerController.fusion_begin`, best kept for the first time a pair discovers a fusion (`FusionBook`) | `c.play({"pos_a": pos_a, "pos_b": pos_b, "color_a": ca, "color_b": cb, "crew_a": ia, "crew_b": ib})` (feet of the two players, `crew_*` are crew model indices 0 to 3). The origin is computed from the two positions (flexible anchor: `stage_mode` is `anchor` where `anchors.json` has `highfive_fusion`, else `supplied`), the orbit is fitted to the real space (`c.fit` reports yaw, direction, radius scale, `tight`), the real players are hidden meanwhile. Without positions the first two `Player` nodes are used. `c.play({"origin": c.origin_between(a, b), ...})` also works. It plays `FusionBurstVFX` itself at the release; pass `"burst": false` if gameplay already spawned one. |

**How the anchor lookup works.** `play({})` with no `origin` calls `CineStage.anchor_for(Game.level_name, anchor_id())` (ids: `van_arrival`, `vault_reveal`, `collapse`, `escape`, `highfive_fusion`). A hit sets `stage_mode = &"anchor"`, places the cinematic at the entry's position and heading, hides `hide_nodes`/`hide_groups`, collects decor AABBs within 45 m (nodes, MultiMesh instances and, windowed, the props merged into `Batch_*` chunks) and keeps the lens out of them. No hit: the old search (van only) or the isolated stage. `targets.anchor = false` skips the lookup. Set `c.use_engine_time_scale = false` for a live match (see below).

### Freezing player input
The cinematics touch no player code. While one runs, on each peer that shows it:

```gdscript
player.rooted_left = 99.0                 # player.gd treats rooted_left > 0 as frozen (no move, jump, crouch)
c.finished.connect(func(): player.rooted_left = 0.0)
```

`rooted_left` is local state here. If the host owns it in your build, set it on the host for every player in the shot.

### Slow motion and the network
`Moments` avoids `Engine.time_scale` on purpose so the host simulation never stutters. These cinematics do use it, as asked, through `CineKit.TimeScale`, which restores the old value on finish, on skip, when the node leaves the tree and when it is deleted. `test_cines.tscn` checks all four.

For a beat that plays while the match is live, set `c.use_engine_time_scale = false` before `play()`. The cinematic then slows only its own clock and the simulation keeps real time. The only difference on screen is that the gameplay `FusionBurstVFX` runs at full speed.

| Cinematic | Time scale |
|---|---|
| van_arrival, vault_reveal | 1.0 throughout |
| collapse_cine | dips to 0.4 for a breath before the ceiling drops |
| escape_cine | 1.0, down to 0.3 through the dives, back to 1.0 as the door slams |
| highfive_fusion_cine | 1.0, down to 0.1 at contact for the 180 degree orbit, speed-ramp back to 1.0 |

## CineKit (`cine_kit.gd`)
- Camera maths: `look`, `orbit`, `shake` (deterministic), `whip`, `spring`, `pulse`, `seg`, `smooth`.
- The same moves as Tweens for any `Camera3D`: `dolly`, `orbit_tween`, `shake_tween`, `whip_tween`.
- `TimeScale`: `set_scale(v)` and `release()`, with the guaranteed restore.
- `Letterbox` (CanvasLayer): `amount`, `slide_in()`, `slide_out()`, `set_grain(on)`, `flash`.
- `Actor`: a crew GLB posed by time. `act(clip, t, loop, weight)` samples the clip's tracks, `stance(name, weight)`, `aim(bone, dir)`, `reach_to(point)`, `bend`, `face`. The shipped clips (idle, run, jump, high_five, power_up) are A-pose based, so the hero poses are hand-made stances: relaxed, hips, crossed, fist_up, ready, dive, cheer, reach.
- `Swarm` and `Rain`: closed-form particles in one MultiMesh (dust, rubble, sparkle), no physics and no GPU simulation.
- Dressing: `beam` (additive light shaft, no volumetric fog), `ring` (shockwave), `ground_glow` (fake wet-road reflection), `billboard`, `spot`, `omni`, `environment`.
- `CineVan` (`cine_van.gd`): the navy and gold getaway van (`laundry_van` 1) with a sliding door, beams and cabin light. `CineSets.street()` (`cine_sets.gd`): the stand-alone museum block, night or dawn.

## Budget (docs/GRAPHICS.md)
No volumetric fog, SSAO or SSR is added. With an `origin` the level's own environment is used untouched.

| Cinematic | Lights it adds | Shadow casters among them |
|---|---|---|
| van_arrival | 4 (3 in a level: the cabin lamp is off) | 0 |
| vault_reveal | 2 | 0 |
| collapse_cine | 4 | 0 |
| escape_cine | 4 | 0 |
| highfive_fusion_cine | 3 | 0 |

The stand-alone stages add their own few lights on top, with at most one shadow caster (the moon or sun, or one spot). Effects are 2 to 5 MultiMesh draws of 40 to 300 quads each.

## Preview, test, re-shoot
```sh
# watch all five in a loop (1-5 jump, Space next, Esc quit)
godot --path game res://cinematics/moments_cine/preview.tscn

# smoke test: play, skip, free mid slow-mo, camera hand-back, time-scale restore (exit 0 = pass)
godot --headless --path game res://cinematics/moments_cine/test_cines.tscn

# in-level test: loads the level with the real HUD, plays van_arrival through CineHooks (default), or --cine=all / one of vault_reveal,
# collapse_cine, escape_cine, highfive_fusion_cine with the engine time scale on. Asserts per cinematic: anchor path, no muted level light,
# at most 3 shadowless added lights, HUD hidden and restored, Engine.time_scale 1.0 after skip and after the cinematic is freed mid-play,
# hidden level nodes restored, keep_clear boxes empty, and every 0.1 s that lens, crew and van never touch collision or decor.
# The fusion also runs at two cramped spots (corner, vault tunnel) to exercise the orbit fit and its tight-lens fallback.
godot --headless --path game res://cinematics/moments_cine/level_cine.tscn -- --test --level=level_00,level_01
godot --headless --path game res://cinematics/moments_cine/level_cine.tscn -- --test --level=level_01,level_00 --cine=all
# the same, windowed (sees the batched props too; needs a display, e.g. xvfb-run with lavapipe, about 2 minutes)
# the same scene shoots in-level stills (HUD on screen before the cinematic hides it):
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver vulkan \
  --audio-driver Dummy --resolution 1600x900 res://cinematics/moments_cine/level_cine.tscn -- --level=level_01 --out=/tmp/cine --quality=medium --times=1.2,5.7
#   other cinematics: ... -- --level=level_01 --cine=all --out=/tmp/cine   (--legacy = the old hookup lines, for before stills)

# re-shoot the stills (4 per cinematic, 1600x900, deterministic, about 1 minute on lavapipe)
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game \
  --rendering-driver vulkan --audio-driver Dummy --resolution 1600x900 \
  res://cinematics/moments_cine/preview.tscn -- --out=/tmp/cine --quality=medium
#   --only=van_arrival,escape_cine   --times=1.2,3.4 (with --only)   still times live in shoot_cines.gd CINES
```
`--quality=medium` (the `Gfx` override) keeps software Vulkan fast. The High preset's FSR2, SSIL and volumetrics take minutes per frame on lavapipe. `--out` must be an absolute path.

Stills are in `screenshots/` (it has a `.gdignore`, so Godot does not import them).

## Not done yet
- No audio. Good cue points: skid 0.9 s, door 2.2 s, landings from 3.1 s (van_arrival); clunks 0.75 / 1.25 / 1.75 s, door 2.15 s (vault_reveal); crack 1.35 s, drop 2.75 s (collapse_cine); blast 1.75 s, peel-out 3.55 s (escape_cine); contact 0.9 s, release 1.38 s (highfive_fusion_cine).
- Not wired into `Game` or `World`. That is the main thread's call; the lines above are the hookup.
- The doubles do not wear the players' regalia, gauntlets or the Heavy's hair cards (`CrewVisual` needs a `Player`).
- level_00 only has `van_arrival` and the flexible fusion anchors (no vault, collapse or getaway site was authored there); levels 02 and 03 have none (all five fall back to the isolated stage).
- The batch-decor clumps (props merged into `Batch_*` chunks) only exist in windowed runs; the headless test cannot see them. Run the in-level test under xvfb too before a props change.
- Never run on a GPU, so the frame rate is unmeasured.


## Live co-op rules (from the PR #71 review)
- Engine-wide slow motion is never applied online: `CineMoment` ignores `use_engine_time_scale` when `Net.is_online`. `CineHooks` also sets it false. Only the shot's own clock slows, so the host and other peers are not slowed.
- Cinematics are local to the peer that triggers them: a cinematic must not move or freeze the shared simulation (alarm, collapse timer, guards). Only the local player's input is frozen (`rooted_left`) and restored in `finished`/`skip`.
- High-five: play it only on a pair's FIRST discovery (Fusion Book entry not yet known), and only for the two fusing peers; repeats stay the normal in-game VFX so repeat fusions stay playable.
- Each cue plays once per trigger: guard the hook with the trigger id. Skip is per peer; others finish normally.
- Acceptance run for the integrator (four peers from the normal lobby): open the vault, trigger a new then a repeat fusion with a remote player; check once-only cues, sim speed, alarm/collapse state, HUD, camera and controls when one peer skips. Then re-run the anchor-clearance check (`level_cine --test --level=level_01 --cine=all`, headless and windowed) against the current museum geometry.
