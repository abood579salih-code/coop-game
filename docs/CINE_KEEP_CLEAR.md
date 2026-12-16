# Cinematic keep-clear volumes

Owner: cinematics thread (`game/cinematics/moments_cine/anchors.json`, the `keep_clear` array of each anchor is the source of truth; this page mirrors it).
Reader: the props/dressing thread. The van arrival plays in the REAL level at an authored anchor. These world-space boxes must stay free of static collision and decor meshes (parked cars, trees, lamps, benches, bins, cones, signs). `StreetDresser`/`Level01Dresser` can read `CineStage.keep_clear_boxes(anchor_data)` (or the JSON) and add them to its `avoid_rects`/`avoid` lists. Nothing in the dressers was edited.

Today nothing collides: with the current dressing both anchors pass the in-level test (`level_cine.tscn -- --test --level=level_00,level_01`), which also asserts that every box below is empty. No prop needs to be removed now. The boxes protect the shot from future dressing changes.

Box format: centre (x, y, z), size (x, y, z), yaw about Y in degrees (180 = the box's local +Z points to world -Z). All metres, world coordinates.

## level_01, Gala Street, `van_arrival`
Anchor: position (16.5, 0, 52.4), heading 180 (museum front at z 41.5 behind the van, camera on the south kerb). Run-up 18 m.

| Box | Centre | Size | Yaw | Note |
|---|---|---|---|---|
| van lane + parking spot | (6.6, 1.9, 48.5) | (25.2, 3.0, 3.8) | 180 | The van drives east along the road centre from x -1.5 to 16.5 and slides about 1.9 m sideways while braking. The north-lane parked cars (x 9 and 22, z 45.6) sit 1 m outside it. |
| hero line-up | (16.5, 1.1, 52.45) | (8.4, 2.2, 1.2) | 180 | Four heroes on the south kerb, x 12.3 to 20.7. The lamp at (13, 53.3) is 0.1 m outside it. |

The camera also uses the sidewalk side (z 53 to 57, up to 6 m high). It is pulled in by `CineKit.safe_camera_pos` against colliders and decor AABBs (trees, lamps, the shop-row trim at z 57.4), so nothing there needs to be kept clear, but a tall new prop at the kerb will push the lens closer.

## level_00, Staff Car Park, `van_arrival`
Anchor: position (62, 0, 42.4), heading 180, `drive_m` 9, `cam_scale` 0.45, `fov_add` 40 (the car park is only 8 m deep between the annex wall at z 36 and the fence at z 44.15, so the lens is close and wide).

| Box | Centre | Size | Yaw | Note |
|---|---|---|---|---|
| van lane + parking spot | (57.25, 1.9, 38.5) | (13.9, 3.0, 3.8) | 180 | Starts after the jump barrier (x 48 to 50). |
| hero line-up | (62.0, 1.1, 42.65) | (8.4, 2.2, 1.2) | 180 | On the spawns (61 to 67, 41). |
