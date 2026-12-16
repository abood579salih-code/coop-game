# Cinematic keep-clear volumes

Owner: cinematics thread (`game/cinematics/moments_cine/anchors.json`, the `keep_clear` array of each anchor is the source of truth; this page mirrors it).
Reader: the props/dressing thread. All five cinematics play in the REAL level at authored anchors (`van_arrival`, `vault_reveal`, `collapse`, `escape` for level_01; `highfive_fusion` is a flexible anchor that adapts, it has no boxes). These world-space boxes must stay free of static collision and decor meshes (parked cars, trees, lamps, benches, bins, cones, signs). `StreetDresser`/`Level01Dresser` can read `CineStage.keep_clear_boxes(anchor_data)` (or the JSON) and add them to its `avoid_rects`/`avoid` lists. Nothing in the dressers was edited.

Today nothing collides: with the current dressing both anchors pass the in-level test (`level_cine.tscn -- --test --level=level_00,level_01`), which also asserts that every box below is empty. No prop needs to be removed now. The boxes protect the shot from future dressing changes.

Box format: centre (x, y, z), size (x, y, z), yaw about Y in degrees (180 = the box's local +Z points to world -Z). All metres, world coordinates.

## level_01, Gala Street, `van_arrival`
Anchor: position (16.5, 0, 52.4), heading 180 (museum front at z 41.5 behind the van, camera on the south kerb). Run-up 12.5 m.

| Box | Centre | Size | Yaw | Note |
|---|---|---|---|---|
| van lane + parking spot | (10.1, 1.9, 48.5) | (18.2, 3.0, 3.8) | 180 | The van drives east along the road centre from x 4 (drive_m 12.5: the invisible west perimeter wall `Boundary/West` fills x -2..0) to 16.5 and slides about 1.9 m sideways while braking. The north-lane parked cars (x 9 and 22, z 45.6) sit 1 m outside it. |
| hero line-up | (16.5, 1.1, 52.45) | (8.4, 2.2, 1.2) | 180 | Four heroes on the south kerb, x 12.3 to 20.7. The lamp at (13, 53.3) is 0.1 m outside it. |

The camera also uses the sidewalk side (z 53 to 57, up to 6 m high). It is pulled in by `CineKit.safe_camera_pos` against colliders and decor AABBs (trees, lamps, the shop-row trim at z 57.4), so nothing there needs to be kept clear, but a tall new prop at the kerb will push the lens closer.

## level_00, Staff Car Park, `van_arrival`
Anchor: position (62, 0, 42.4), heading 180, `drive_m` 9, `cam_scale` 0.45, `fov_add` 40 (the car park is only 8 m deep between the annex wall at z 36 and the fence at z 44.15, so the lens is close and wide).

| Box | Centre | Size | Yaw | Note |
|---|---|---|---|---|
| van lane + parking spot | (57.25, 1.9, 38.5) | (13.9, 3.0, 3.8) | 180 | Starts after the jump barrier (x 48 to 50). |
| hero line-up | (62.0, 1.1, 42.65) | (8.4, 2.2, 1.2) | 180 | On the spawns (61 to 67, 41). |

## level_01, Laser Hall to vault doorway, `vault_reveal`
Anchor: position (52, 6, 7), heading 270 (local -Z = +X world = into the vault; the camera shoots from the anteroom, y 6 is the upper floor). The doorway is a 2 m wide, 3 m high opening in a 2 m thick wall (tunnel x 52..54, z 6..8). Call the cinematic after the level has opened the gate (`set_gate_open("vault_door", true)`): the camera flies through the tunnel. `Gate_vault_door` is hidden meanwhile, a stand-in door swings open, and the real prize at (65, 6, 17) is filmed.

| Box | Centre | Size (local x, y, z) | Yaw | Note |
|---|---|---|---|---|
| anteroom approach | (47.5, 7.6, 7.0) | (3.0, 3.2, 9.0) | 270 | Camera dolly (up to 8 m back from the door) and the swing of the door leaf. The code keypad (51.9, 7.3, 5.0) is 0.5 m outside it. |
| doorway tunnel | (54.5, 7.5, 7.0) | (1.8, 2.8, 5.0) | 270 | The tunnel and 3 m of vault floor behind it: the lens flies through. |

## level_01, Atrium of Me, `collapse`
Anchor: position (43.5, 0, 7.8), heading 270 (camera and crack face the east wall at x 52), `wall_distance` 8, `ceiling` 5.5, `half_width` 3.2, `back_m` 2.

| Box | Centre | Size (local x, y, z) | Yaw | Note |
|---|---|---|---|---|
| crack strip and rubble zone | (47.75, 2.75, 7.8) | (6.4, 5.5, 8.5) | 270 | World x 43.5..52, z 4.6..11.0. The corner statue (49.8, 1.5) and the info board (45.2..46.1, 11.3..11.9) are just outside. |
| camera run | (37.75, 1.6, 7.2) | (5.6, 2.4, 11.5) | 270 | World x 32..43.5, z 4.4..10.0, eye height. The statue block (x 37..43, z 20.5..27) is behind the last shot. |

## level_01, front door, `escape`
Anchor: position (67.45, 0, 46.5), heading 0 (local +X = east = the way out, local -Z = north = the museum). The van waits at (67.45, 48), where the getaway truck ride ends; the level's `GetawayTruck` is hidden meanwhile. The crew runs down the front steps (2.9 m between the handrails at x 65.4 and 68.6, canopy to z 41.8) in two lanes. `drive_scale` 0.3 (the street ends at x 80), `crane_x` 3 (a tree canopy stands at x 49..56, z 51..58).

| Box | Centre | Size | Yaw | Note |
|---|---|---|---|---|
| van parking spot and the run east | (72.5, 1.4, 48.5) | (14.0, 2.8, 3.4) | 0 | North lane. |
| crew run from the door | (67.0, 1.1, 45.0) | (3.0, 2.2, 5.0) | 0 | Between the handrails, from the steps to the van door. |
| camera low east of the van | (71.2, 1.4, 46.0) | (2.6, 2.8, 2.6) | 0 | The bollard at (71.9, 43.8) is 0.9 m outside it. |

## `highfive_fusion`, flexible
No boxes. The frame comes from the two players' positions; the cinematic samples its camera orbit (every 0.1 s) against colliders and decor with shape queries and shifts the orbit (yaw, direction, radius), never the heroes, falling back to a tight lens. Props thread: nothing to keep clear, but a very cramped spot (a 2 m corridor) ends in the tight lens.

## Decor with no collider (heads-up)
Props merged into `Batch_*` chunks (DecorSmall) have neither a node nor a collider. `CineStage.decor_aabbs` rebuilds them from the chunk triangles (clumps between knee and head height, windowed runs only, headless meshes carry no triangles). Examples found: the info-board stand at (45.2, 11.3) in the atrium, the handrails at x 65.4 and 68.6 by the front door.
