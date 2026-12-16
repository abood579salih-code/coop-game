# Character pipeline (crew, Big Guy, guards)

Owner: Claude thread "Bring level 1 characters to life". Reviewers: GPT (task 021). Code: `game/player/crew_visual.gd`, `game/player/character_quality.gd`, `game/big_guy/big_guy.gd`.

## 1. Import settings (every character .glb)
| Setting | Value | Why |
|---|---|---|
| `meshes/generate_lods` | true | Godot builds LODs; `CharacterQuality` sets `lod_bias` 1.0 |
| `meshes/create_shadow_meshes` | true | cheaper shadow pass |
| `nodes/apply_root_scale` | true, `root_scale` 1.0 | no hidden scale on the root |
| `animation/import` | true, `fps` 30 | clips ship in the same glb |
| `animation/remove_immutable_tracks` | true | smaller clips |
| `animation/import_rest_as_RESET` | false (current crew files) | keep as is, do not change per file |
Never edit the .glb from the game side; fixes go back to GPT or are done in code (CharacterQuality).

## 2. Scale and offset conventions
- Units: 1 unit = 1 m, Y-up, origin at the feet, facing -Z, about 1.8 m tall for crew.
- `CrewVisual` sits under the player's Body at `position.y = -0.9` (capsule centre to feet). Do not bake this offset into the glb.
- Body owns scale, knockout tilt and hiding; PlayerFeel leans/scales the CrewVisual node. Do not fight it from the model.
- `RADII = [0.071, 0.113, 0.076, 0.061]` (index = showoff, heavy, menace, professional) is the forearm radius for the power gauntlets. A new rig must keep forearm width near these or update RADII.
- Big Guy: glb is a 2.6 m uniform, `MODEL_SCALE` 1.2 in `big_guy.gd`.
- Model index = `color_index % 4`, identical on every peer.

## 3. Required clips and bones
Required (CrewVisual refuses the model and falls back to the capsule without `idle`): `idle`, `run`, `jump`, `power_up`, `high_five`.
Optional (picked up automatically, each falls back): `walk`, `jog`, `sprint`, `start`, `stop`, `turn_180`, `jump_start`, `fall`, `land_soft`, `land_hard`, `crouch_idle`, `crouch_walk`, `slide`, `mantle`, `knocked_out`, `get_up`. Looping ones (idle, run, walk, jog, sprint, fall, crouch_idle, crouch_walk, knocked_out) are forced to loop in code.
Clip names are lowercase snake_case, one `AnimationPlayer` named `AnimationPlayer`, one `Skeleton3D`.
Bones the code mounts things on: `Head`, `Chest`, `RightLowerArm`, `LeftLowerArm`, `RightHand`, `LeftHand`. Keep these exact names.

## 4. GPT delivery checklist (skeleton and naming)
- [ ] Same bone names and rest pose as the existing crew rig (humanoid, `Hips` root, `Spine`, `Chest`, `Head`, arms, legs).
- [ ] No scale on bones in rest pose; no negative scale; no extra root transforms.
- [ ] Clips authored at 30 fps, loop clips start and end on the same pose.
- [ ] Single mesh (or head + body only), one material, one texture set, no vertex-color-only mixes.
- [ ] Hair/cape/cloth as extra bones with `Hair_*`, `Cape_*`, `Cloth_*` prefixes (for secondary motion later).
- [ ] Naming: `<role>.glb` (`showoff.glb`), no spaces, no version suffix; animation-only files named `<role>_anims.glb`.
- [ ] Generating script under `tools/blender/`, plus `preview.png`.

## 5. Budget (100 FPS on an RTX 4060 laptop, 4 players + guards)
| Item | Limit |
|---|---|
| Player (crew) triangles | <= 40,000 each (LOD0), LODs auto-generated |
| Big Guy | <= 60,000 (one on screen) |
| Guard triangles | <= 25,000 each (task 011 is stricter at 3,000; a middle ground is fine if the silhouette needs it) |
| Textures | 2K max (2048x2048) base color; 1K for guards; no separate 4K |
| Materials | 1 per character, 1 surface |
| Bones | <= 80 skinned, <= 4 weights per vertex |
These are proposals (INFERRED from the 100 FPS target, not measured). Measure with `tools/run_perf.sh` before raising them.

## 6. LOD plan
1. Godot auto LODs (import `generate_lods`) with `lod_bias` 1.0: distant characters drop triangles.
2. `CharacterQuality` culls crew and guards past 60 m with a `FADE_SELF` margin of 5 m.
3. `CrewVisual` pauses the AnimationPlayer when off screen (VisibleOnScreenNotifier3D).
4. Ask GPT for hand-made LOD1 only if the auto LODs break the silhouette (screenshot proof).

## 7. Guard integration path
Guards are capsules in `game/ai/guard_agent.gd`. `GuardManager.agent_scene` (export, `game/ai/guard_manager.gd`) is unused: set it to a PackedScene whose root has GuardAgent's three methods (see the header of `guard_agent.gd`). Plan: wrapper scene `guard_model.tscn` = GuardAgent root + the glb instance + `CharacterQuality.apply(model, &"guard")`. Variants (task 011): `patrol`, `heavy`, `camera_tech`, `dog_handler`, `night_manager`. Clips: `idle`, `walk`, `run`, `alert`, `search`, `stunned`, `knocked_out`. Guards share one skeleton so one wrapper animates all five.

## 8. CharacterQuality helper
`CharacterQuality.apply(model: Node3D, role: StringName)`, called right after `PlayerReadability.apply` in `crew_visual.gd` (role `&"crew"`) and `big_guy.gd` (role `&"boss"`, no distance cull). Per MeshInstance3D: shadows ON, `gi_mode` DISABLED, `lod_bias` 1.0; crew/guard: `visibility_range_end` 60 m, margin 5 m, fade SELF. Per StandardMaterial3D surface (duplicated first, albedo untouched): roughness >= 0.55, `metallic_specular` <= 0.35, rim 0.25 (tint 0.5), backlight on. Opt out per mesh with `set_meta("no_quality", true)`. Non-standard materials are skipped.

## 9. QA checklist for a delivery
- [ ] Imports with no errors or warnings in the Godot console.
- [ ] CrewVisual.setup returns true (not the capsule fallback); all required clips present.
- [ ] Triangle count, texture size and material count within section 5 (report the numbers).
- [ ] Height about 1.8 m and feet at the capsule bottom with `position.y = -0.9`.
- [ ] Gauntlets sit on the forearm (RADII still right); hair/regalia mounts on `Head`/`Chest` look right.
- [ ] Run, jump, high five, knocked out look right; no foot sliding at walk, run, sprint.
- [ ] Screenshots under level 1 lighting (`tools/shots.sh`): front, side, back, at 3 m and 15 m; no plastic shine, rim colour readable.
- [ ] Phasing (60% transparency) and knockout tilt still look fine.
- [ ] Perf: `tools/run_perf.sh` with 4 players, frame time not worse than the baseline by more than 2%.
- [ ] No files changed outside the task's output paths.
