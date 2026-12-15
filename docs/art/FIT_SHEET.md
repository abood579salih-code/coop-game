# Level 01 fit sheet for GPT environment assets

Where every first-batch prop sits in Level 01 ("Opening Night"), so replacement models fit the existing gameplay boxes. Units are metres; +x east, +z south (toward the street), y up. Cell centre = (col×2+1, row×2+1); ground y=0, upper y=6, roof y=12. Status: VERIFIED = the cited line was read; INFERRED = calculated from the cited lines (arithmetic shown); NOT FOUND = searched `level_01.json`, `build_level_01.gd` and `README.md` and it is not there.

Sources: `docs/ART_DIRECTION_V2.md`, `game/levels/level_01/level_01.json` (JSON), `game/levels/level_01/tools/build_level_01.gd` (gd), `game/levels/level_01/README.md`.

## 0. First-batch asset ids (task 1)

Section 4 "First batch (highest impact)" is `docs/ART_DIRECTION_V2.md` lines 86 to 101. Twelve assets, A1 to A12. Rows quoted verbatim:

```
ART_DIRECTION_V2.md:90
| A1 | `collector_statue` (hero) | 60k | 2K | 3 | existing boxes | "Colossal white Carrara marble statue of a vain masked villain-king, arms raised in triumph, heavy cape with deep sculpted folds, polished brass crown and belt, classical heroic anatomy, on a stepped black-and-gold marble plinth with an engraved plaque." |
ART_DIRECTION_V2.md:91
| A2 | `museum_portico` (hero) | 35k | 2K | 3 | steps + 4 column boxes | "Beaux-arts limestone museum entrance portico: four fluted Ionic columns on plinths, entablature and triangular pediment with carved relief, wide stone steps, tall bronze double doors with glass panels, two wrought-iron lanterns." |
ART_DIRECTION_V2.md:92
| A3 | `sedan_a` (vehicles) | 22k | 2K | 3 | 2 boxes | "1990s four-door city sedan, smooth curved body panels, glossy clearcoat paint, chrome trim, detailed wheels and tyres, clear glass, headlight and tail-light lenses, slightly rain-wet." (paint as tint mask; 6 colours in code) |
ART_DIRECTION_V2.md:93
| A4 | `box_van` (vehicles) | 24k | 2K | 3 | 2 boxes | "White laundry delivery step-van, rounded cab, roll-up rear door, side panels with rivets, steel bumpers, worn tyres, light road grime along the sills." |
ART_DIRECTION_V2.md:94
| A5 | `street_tree_a/b` (vegetation) | 12k | 2K atlas | 3 (LOD2 = crossed cards) | trunk box | "Mature London plane street tree trunk and branch structure without leaves, tapering mottled bark, trunk forking into five main limbs, natural asymmetry." (leaf clusters added by Blender script from a leaf atlas; green and rust variants) |
ART_DIRECTION_V2.md:95
| A6 | `streetlamp_iron` (street) | 5k | 1K | 2 | pole box | "Victorian cast-iron street lamp, fluted column with ornate base, curved swan-neck arm, glass lantern head with brass cap, dark green-black paint with chipped edges." |
ART_DIRECTION_V2.md:96
| A7 | `classical_kit`: column 4 m, column 6 m, pilaster, arch surround, door casing (interior) | 2-8k each | one 2K atlas | 2 | column box | "Cream limestone Ionic column with fluted shaft, moulded base and scroll capital." / "matching flat pilaster" / "matching round-headed arch surround with keystone" / "matching panelled door architrave with cornice hood". Shaft separable so height can stretch. |
ART_DIRECTION_V2.md:97
| A8 | `facade_kit_a`: sash window unit, tall arched window, entry door with stoop, shopfront bay 4 m with awning, cornice 2 m, string course 2 m (facade) | 1-6k each | one 2K atlas | 2 | stoop, awning posts | "Prewar New York brick-and-brownstone building facade piece: [piece], deep reveal, carved stone surround and projecting sill, painted timber frame, weathered." Awning: "striped canvas shop awning with scalloped valance and iron arms". |
ART_DIRECTION_V2.md:98
| A9 | `stair_kit`: baluster, newel post, handrail 2 m, tread with nosing (interior) | 0.3-1.5k each | one 1K atlas | 1 | none (code) | "Turned dark walnut stair baluster with brass collar." / "square panelled newel post with brass ball finial" / "moulded walnut handrail section" / "white marble stair tread with bullnose edge and brass stair rod". |
ART_DIRECTION_V2.md:99
| A10 | `vault_door` (hero) | 25k | 2K | 3 | collar boxes | "Massive circular bank vault door, 3 m diameter, brushed stainless steel, ring of chromed locking bolts, central spoked brass handwheel with gearing, heavy hinge arm, thick stepped steel door frame collar." Door leaf and frame as separate nodes, pivot on the hinge. |
ART_DIRECTION_V2.md:100
| A11 | `museum_set`: display case, plinth, pickup pedestal with glass dome, bench, stanchion + rope, chandelier, wall sconce, gilded frame x3 (interior) | 0.5-8k each | one 2K atlas | 2 | 1 box each | "Museum [piece], polished brass and dark marble, bevelled glass, red velvet." Chandelier: "tiered crystal and brass chandelier with candle bulbs". Frames: "ornate carved gilded picture frame, empty". |
ART_DIRECTION_V2.md:101
| A12 | `street_set`: bench, litter bin, fire hydrant, bollard, newspaper box, traffic cone, mailbox, parking meter, tree grate, manhole cover (street) | 0.3-3k each | one 2K atlas | 1-2 | 1 box each | "City street [piece], painted cast metal, chipped paint, rust at the base, rain-wet." |
```

## 1. Shared constants (used by every table below)

| field | value | source (file:line) | status |
|---|---|---|---|
| cell size | 2.0 m per cell | JSON:7 `"cell_m": 2.0`; gd:11 | VERIFIED |
| world cell centre | x = col×2+1, z = row×2+1 | JSON:12; gd:239 | VERIFIED |
| building rows | rows 0-19 are the lair (z 0-40 m); rows 20-27 the street (z 40-56 m) | gd:13 | VERIFIED |
| floors | ground 0.0, upper 6.0, roof 12.0 | JSON:14-16; gd:21 | VERIFIED |
| wall height | 6.0 m | JSON:18; gd:15 | VERIFIED |
| wall thickness | 2.0 m (one grid cell per wall cell) | README:116; gd:427 | VERIFIED |
| player jump | 1.5 m | JSON:19 | VERIFIED |
| door height (standard) | 3.0 m | gd:17 `DOOR_H` | VERIFIED |
| vent height | 0.5 m | gd:18 `VENT_H` | VERIFIED |
| parapet height | 1.2 m above the upper floor (top y 7.2) | gd:19, gd:435 | VERIFIED |
| rail height | 1.1 m | gd:20 `RAIL_H`, gd:458 | VERIFIED |
| slab thickness | ground 0.5 m (top y 0.0); upper 0.5 m (y 5.5-6.0) | gd:16, gd:358-359, gd:394 | VERIFIED |
| navmesh slope / player slope | navmesh 40 deg, player 45 deg; navmesh agent radius 0.5, climb 0.25 | gd:489 (comment), gd:948, gd:950, gd:951 | VERIFIED |

## 2. Asset tables (task 2 and task 3)

### A1 `collector_statue` (hero)

Statue box list is built from the `statue` marker rect. Every part has identity rotation.

| field | value | source (file:line) | status |
|---|---|---|---|
| level slot | `statue` marker, rect cols 18-21, rows 10-13, ground floor (atrium) | JSON:545-550; floor JSON:544 | VERIFIED |
| footprint | 8 m x 8 m, x 36 to 44, z 20 to 28 | JSON:546-549 (18,10,21,13); arithmetic (21-18+1)×2 = 8, 18×2 = 36, 10×2 = 20 | INFERRED |
| footprint centre (x, y, z) | (40, 0, 24) | gd:529 `_rect_center`; arithmetic 36+4, 20+4 | INFERRED |
| plinth box | centre (40, 0.75, 24), size 6 x 1.5 x 6, y 0 to 1.5 | gd:532, gd:541 (offset 0) | INFERRED |
| body box | centre (40, 4.5, 24), size 3 x 6 x 3, y 1.5 to 7.5 | gd:533 | INFERRED |
| head box | centre (40, 8.5, 24), size 2.4 x 2 x 2.4, y 7.5 to 9.5 | gd:534 | INFERRED |
| crown box | centre (40, 10.0, 24), size 3 x 1 x 3, y 9.5 to 10.5 | gd:535 | INFERRED |
| arm L box | centre (37.8, 8.0, 24), size 0.8 x 4 x 0.8, y 6 to 10 | gd:536 (offset -2.2) | INFERRED |
| arm R box | centre (42.2, 8.0, 24), size 0.8 x 4 x 0.8, y 6 to 10 | gd:537 (offset +2.2) | INFERRED |
| overall height | 10.5 m (crown top) | JSON:551 `height_m` 10.5; gd:535 gives 9.5 + 1 | VERIFIED |
| rotation / facing | none. Facing toward the street is not defined | gd:157 `Basis.IDENTITY`; gd:541 | VERIFIED |
| collision | six StaticBody3D boxes in group `statue` (topples at t=60) | gd:541-542; collapse t=60 event JSON:982-986 | VERIFIED |
| swap canister | y = 10.5 + 0.4 = 10.9 (crown is the canister spot) | gd:724; JSON:551 | VERIFIED |
| clearance | none defined beyond the plinth footprint | gd:529-541 | INFERRED |

### A2 `museum_portico` (hero)

| field | value | source (file:line) | status |
|---|---|---|---|
| level slot | no portico. The only entrance is the `front_door` opening, cell [33,19], ground floor | JSON:248-254 (cell values 251-252, type 254) | VERIFIED |
| opening centre (x, y, z) | (67, 0, 39) | JSON:251-252; gd:239 (33×2+1, 19×2+1) | INFERRED |
| opening size | 2.0 m wide (x 66 to 68) x 3.0 m high (y 0 to 3) | gd:11 (cell 2 m), gd:17 (DOOR_H 3.0), gd:444 | INFERRED |
| lintel | size 2 x 3 x 2, centre (67, 4.5, 39), y 3.0 to 6.0 | gd:449-450 | INFERRED |
| gate | none. `front_door` is not in the closed list | gd:575 | VERIFIED |
| facade outer face | z = 40.0 (row 19 spans z 38 to 40, street starts at z 40) | gd:13; JSON:35-40 | INFERRED |
| street side | +z (south), which is the facade's outside | JSON:12 | VERIFIED |
| threshold | street and lobby slabs both top out at y 0, so no step | gd:16, gd:358-359 | INFERRED |
| portico footprint, steps, pediment | NOT FOUND. Searched JSON, gd, README: no step, column or pediment geometry | (search) | NOT FOUND |
| street clearance in front of door | street z 40 to 56 (16 m deep). Streetlamp light at (70, 5.0, 46) is light only, no collision | JSON:35-40; gd:909 | INFERRED |

### A3 `sedan_a` (vehicles): free placement

| field | value | source (file:line) | status |
|---|---|---|---|
| level slot | NOT FOUND. No sedan is placed. Only the parked ice-cream truck (escape plant) occupies a vehicle slot | (search); JSON:457-465 | NOT FOUND |
| free placement | yes, anywhere on the street slab (z 40 to 56, x 0 to 80) | JSON:35-40 | INFERRED |
| nearest fixed vehicle slot (truck, `plant_car`) | cell [4,21] | JSON:462-463 (values 4, 21); JSON:458 type escape_plant | VERIFIED |
| truck proxy footprint (visual only, no collision) | centre (9, 1.2, 43); size 4.5 x 2.4 x 2.2; x 6.75 to 11.25, z 41.9 to 44.1 | gd:657 (size), gd:679 (offset 0,1.2,0), gd:239 (cell centre), gd:179-187 (visual, no collision) | INFERRED |
| getaway exit zone (not a collider) | min (5, 0, 41), size 8 x 3 x 4, so x 5 to 13, z 41 to 45, y 0 to 3 | gd:811-812 | INFERRED |
| street clearance | street 80 m x 16 m. No kerb or lane width defined | JSON:35-40 | INFERRED |
| lane / sidewalk width | NOT FOUND | (search) | NOT FOUND |
| design target size | 4.6 x 1.85 x 1.45 | ART_DIRECTION_V2.md:71 | VERIFIED |

### A4 `box_van` (vehicles)

| field | value | source (file:line) | status |
|---|---|---|---|
| level slot | `van` marker "Laundry van", cell [20,23], ground floor | JSON:447-454 (cell values 451-452, floor 449, notes 454) | VERIFIED |
| marker cell centre | (41, 0, 47) | JSON:451-452; gd:239 (20×2+1, 23×2+1) | INFERRED |
| collision box centre | (41, 1.3, 47) | gd:555 `van + (-2.5, 0, -1.2)` as min corner; gd:157 centre = min + size/2 | INFERRED |
| collision size | 5.0 x 2.6 x 2.4 (x is the long axis) | gd:555 | VERIFIED |
| footprint | x 38.5 to 43.5, z 45.8 to 48.2, y 0 to 2.6 | gd:555, gd:157 | INFERRED |
| rotation / facing | none (identity). Long axis along world x | gd:157 | VERIFIED |
| navmesh | box is under Props, which is under Nav, so it is a navmesh obstacle | gd:64, gd:944-958 | VERIFIED |
| clearance | street south edge z 56; van rear face z 48.2 leaves 7.8 m to the edge | JSON:35-40; arithmetic 56 - 48.2 | INFERRED |
| design target collision | 2 boxes (ART says 2) vs 1 box in level | ART_DIRECTION_V2.md:93; gd:555 | VERIFIED |

### A5 `street_tree_a/b` (vegetation): free placement

| field | value | source (file:line) | status |
|---|---|---|---|
| level slot | NOT FOUND. No tree, tree pit or planter in JSON, gd or README | (search) | NOT FOUND |
| free placement | yes, street only (z 40 to 56) | JSON:35-40 | INFERRED |
| clearance | no collision defined for trees. Street 16 m deep | JSON:35-40 | INFERRED |
| design target | street tree 8-10 m; tree pits with grates (F10) | ART_DIRECTION_V2.md:71; ART_DIRECTION_V2.md:50 | VERIFIED |

### A6 `streetlamp_iron` (street): free placement, light slots only

| field | value | source (file:line) | status |
|---|---|---|---|
| level slot | NOT FOUND as a prop. Only light sources exist | (search); gd:908-909 | NOT FOUND |
| light positions (implied lamp slots) | (10, 5.0, 46), (30, 5.0, 46), (50, 5.0, 46), (70, 5.0, 46) | gd:909 `Vector3(10 + i*20, 5.0, 46)`, i = 0..3 | VERIFIED |
| spacing | 20 m | gd:909 (i×20) | VERIFIED |
| light height | 5.0 m. Design target is 7.5 m (conflict) | gd:909; ART_DIRECTION_V2.md:71 | VERIFIED |
| light range / energy | 16.0 m / 1.6 | gd:909 | VERIFIED |
| design target range | pools 12 m, lamps 7-8 m tall (conflict with range 16 m) | ART_DIRECTION_V2.md:66 | VERIFIED |
| collision | none in the level | gd:909 (light only) | VERIFIED |
| clearance | lamp line z = 46, which is 6 m from the facade (z 40) and 10 m from the south edge (z 56) | gd:909; JSON:35-40; arithmetic | INFERRED |

### A7 `classical_kit` (columns, pilaster, arch, door casing)

| field | value | source (file:line) | status |
|---|---|---|---|
| column 4 m / column 6 m | NOT FOUND. No column boxes anywhere; the level has no columns | (search) | NOT FOUND |
| pilaster | NOT FOUND | (search) | NOT FOUND |
| arch surround | NOT FOUND. Openings are rectangular | gd:444-450 | NOT FOUND |
| door casing: opening width | 2.0 m (one cell) | gd:11, gd:449-450 | INFERRED |
| door casing: opening height | 3.0 m; lintel 3.0 to 6.0 above it | gd:17, gd:444, gd:449-450 | VERIFIED |
| casing reveal | 20-30 cm inside a 2.0 m wall, so the reveal fits | ART_DIRECTION_V2.md:44; gd:427; README:116 | INFERRED |
| interior door openings (type `door`) | d_gal_atr cell [13,6]; d_gal_dock [6,12]; d_atr_lob [26,10]; d_lob_gift [30,5]; d_sec_ante [13,3] (upper); d_ante_mez [20,5] (upper); d_mez_ter [26,16] (upper) | JSON:192-198, 203-209, 214-220, 225-231, 336-342, 347-353, 370-376 (cell and type values sit within these blocks) | VERIFIED |

### A8 `facade_kit_a` (windows, stoop, shopfront, cornice, string course)

| field | value | source (file:line) | status |
|---|---|---|---|
| window (only window opening) | `giftshop_window`, cell [30,0], back alley side | gd:316-317 | VERIFIED |
| window centre (x, y, z) | (61, 2.0, 1) | gd:589 (y = 0 + 1.0 + 2.0/2); gd:239 (30×2+1, 0×2+1) | INFERRED |
| window glass opening | 2.0 wide x 2.0 high, y 1.0 to 3.0 | gd:586 (h 2.0), gd:587 (size C, h, 0.3 since ew is true) | INFERRED |
| sill | 2 x 1 x 2, y 0 to 1.0 | gd:448 | VERIFIED |
| lintel above window | 2 x 3 x 2, y 3.0 to 6.0 | gd:444 (low = DOOR_H), gd:449-450 | INFERRED |
| entry door with stoop | the front door is a 2 m x 3 m opening with no stoop | JSON:250-254; gd:444 | VERIFIED |
| stoop / steps | NOT FOUND | (search) | NOT FOUND |
| shopfront bay 4 m, awning | NOT FOUND. Street-side facade is a solid 6 m wall | gd:427 | NOT FOUND |
| cornice / string course | NOT FOUND. Only roof edge: 0.6 m high x 0.3 m thick at y 12.0-12.6 | gd:471-476 | NOT FOUND |
| parapet (terrace edge) | y 6.0 to 7.2; cells row 19 cols 27+ and col 39 rows 14-18 | gd:19, gd:334-335, gd:435, gd:437 | VERIFIED |
| modular grid | 2.0 m cells | gd:11 | VERIFIED |

### A9 `stair_kit` (balusters, newel, handrail, tread)

Stairs in the level are ramps (slabs). There are no treads, risers, balusters or newels.

| field | value | source (file:line) | status |
|---|---|---|---|
| atrium stair hole | cols 24, rows 15-17 (x 48-50, z 30-36) | JSON:308-312 (upper_rect 24,15,25,18); gd:325-327 | INFERRED |
| atrium ramp | from (49, 0, 28) to (49, 6, 36); run 8 m, rise 6 m, length 10 m, slope 36.87 deg | gd:493; arithmetic: 6/8 = 0.75, atan = 36.87 | INFERRED |
| atrium ramp width / thickness | 2.0 m wide, 0.3 m thick slab | gd:506, gd:514 | VERIFIED |
| atrium ramp angle comment | "36.9 degrees" | gd:487-489 | VERIFIED |
| back stair (rect cols 1-2, rows 9-11) | x 2-6, z 18-24 carved as stairwell | JSON:318-323; gd:319-320 | VERIFIED |
| back stair flight A | from (5, 0, 18) to (5, 3, 22): run 4 m, rise 3 m, length 5 m, 36.87 deg | gd:498, gd:500, gd:495 (run = (3-1)×2 = 4) | INFERRED |
| back stair landing | x 2-6, z 22-24, top at y 3.0, 0.3 thick | gd:501 | VERIFIED |
| back stair flight B | from (3, 3, 22) to (3, 6, 18) | gd:499, gd:502 | VERIFIED |
| treads / risers | NOT FOUND (ramps only) | gd:493-502 | NOT FOUND |
| handrail (atrium stair, north) | centre-line box x 48-50, z 29.8-30.0, y 6.0-7.1 (2 m long) | gd:463 | VERIFIED |
| handrail (back stair, north) | box x 4-6, z 17.8-18.0, y 6.0-7.1 (2 m long) | gd:468 | VERIFIED |
| balusters / newels | NOT FOUND | (search) | NOT FOUND |
| design target | riser 0.17, tread 0.29, handrail 1.0 | ART_DIRECTION_V2.md:71 | VERIFIED |

### A10 `vault_door` (hero)

| field | value | source (file:line) | status |
|---|---|---|---|
| level slot | `vault_door`, cell [26,3], upper floor (anteroom to vault) | JSON:358-364 (cell values 361-362; type 364; floor 359) | VERIFIED |
| cell centre | (53, 6.0, 7) | gd:239 (26×2+1, 3×2+1); floor gd:21 | INFERRED |
| opening | x 52 to 54 (2.0 m, the wall), z 6 to 8, y 6 to 9 (3.0 m high) | gd:17, gd:444, gd:449-450 | INFERRED |
| gate (closed door leaf) | size 0.3 x 3.0 x 2.0 (thin along x, 2 m along z), centre (53, 7.5, 7) | gd:575, gd:586-589; orientation: gd:584-587 with neighbours (25,3) and (27,3) both room cells so ew = false | INFERRED |
| lintel | size 2 x 3 x 2, centre (53, 10.5, 7), y 9 to 12 | gd:449-450 | INFERRED |
| wall the door sits in | 2.0 m thick cell (x 52 to 54) | gd:427; README:116 | VERIFIED |
| fit conflict | the asset is 3 m diameter (ART A10) but the opening is 2.0 m wide x 3.0 m high | ART_DIRECTION_V2.md:99; gd:587 | INFERRED |
| collar depth needed | at least 30 cm (F4) inside the 2.0 m wall | ART_DIRECTION_V2.md:44 | VERIFIED |
| rotation / facing | the gate is axis-aligned, no rotation. Door faces the anteroom on the west and the vault on the east | gd:157 (identity), gd:584-587 | VERIFIED |

### A11 `museum_set` (display case, plinth, pickup pedestal, bench, stanchion, chandelier, sconce, frame)

| field | value | source (file:line) | status |
|---|---|---|---|
| display case, gallery case A | cell [4,3] (canister shrink), ground | JSON:627-632 (cell values 630-631) | VERIFIED |
| display case A centre | (9, 1.7, 7); size 1.4 cube, y 1.0 to 2.4 | gd:598-599 (offset -0.7, 1.0, -0.7; size 1.4); gd:239 (4×2+1, 3×2+1) | INFERRED |
| display case B centre | (19, 1.7, 7); cell [9,3] | JSON:639-642 (cell values 640-641); gd:598-599 | INFERRED |
| case plinth (pedestal) | 1.2 x 1.0 x 1.2, centre (9, 0.5, 7) and (19, 0.5, 7), y 0 to 1.0 | gd:549 | INFERRED |
| case over plinth | case 1.4 m vs plinth 1.2 m, overhang 0.1 m per side | arithmetic from gd:549 and gd:599 | INFERRED |
| canister in case | y = 0 + 1.4 = 1.4 (bottom 1.1, 0.1 above plinth top) | gd:722, gd:717-719 (height 0.6) | INFERRED |
| upper pickup pedestal (grow) | cell [29,3]; plinth 1.2 x 1.0 x 1.2 centre (59, 6.5, 7), y 6.0 to 7.0; canister y 7.4 | JSON:657-661 (cell 660-661); gd:549; gd:722 | INFERRED |
| upper pickup pedestal (phase) | cell [36,3]; plinth centre (73, 6.5, 7), y 6.0 to 7.0 | JSON:667-672 (cell 670-671); gd:549 | INFERRED |
| centerpiece pedestal | size 2.4 x 0.4 x 2.4, centre (65, 6.2, 17), y 6.0 to 6.4 | gd:551; JSON:681-684 (cell 682-683) | INFERRED |
| centerpiece prize proxy | marker y 6.4; proxy box 1.2 x 1.8 x 1.2, centre y 7.3 | gd:685, gd:687, gd:656 | INFERRED |
| glass dome | NOT FOUND (no dome geometry, only the case and plinth boxes) | (search) | NOT FOUND |
| bench, stanchion + rope, chandelier, wall sconce, gilded frame | NOT FOUND. Only omni lights, atrium `Light_atrium_top` at (33, 11, 24) (INFERRED from gd:903) | (search); gd:903 | NOT FOUND |
| collision | case and plinth are StaticBody3D boxes; case is in group `gate` (display_case) | gd:598-600 | VERIFIED |

### A12 `street_set` (street furniture)

| field | value | source (file:line) | status |
|---|---|---|---|
| newspaper box | cell [12,26], street | JSON:575-578 (cell values 576-577) | VERIFIED |
| newspaper box centre (x, y, z) | (25, 0.6, 53); size 0.8 x 1.2 x 0.8, footprint x 24.6-25.4, z 52.6-53.4 | gd:552-553; gd:239 | INFERRED |
| newspaper box collision | one box, navmesh obstacle (under Props) | gd:553, gd:64 | VERIFIED |
| doodle canister on box | y = 1.6 (canister 0.6 tall, bottom 1.3, 0.1 above box top 1.2) | gd:726, gd:719 | INFERRED |
| clearance to south edge | street south edge z 56; box at z 53 leaves 3 m | JSON:35-40 | INFERRED |
| bench, litter bin, hydrant, bollard, cone, mailbox, parking meter, grate, manhole | NOT FOUND. Only the newspaper box and the van/truck exist on the street | (search) | NOT FOUND |
| kerb / sidewalk / gutter / road camber | NOT FOUND. The street is a single flat slab (see section 4) | gd:357-359; (search) | NOT FOUND |

## 3. Openings, walls, stairs, street (task 4)

### 3a. Door and opening sizes

| field | value | source (file:line) | status |
|---|---|---|---|
| standard door (open) | 2.0 m wide x 3.0 m high; lintel 3.0 to 6.0 | gd:11, gd:17, gd:444, gd:449-450 | INFERRED |
| closed doorway (gate) | leaf 2.0 x 3.0 x 0.3 (or 0.3 x 3.0 x 2.0 when the wall runs along z) | gd:586-587, gd:589 | VERIFIED |
| closed door types | `vault_door`, `cell_door`, `shutter`, `window` | gd:575 | VERIFIED |
| front door | open 2.0 x 3.0, no gate | JSON:248-254; gd:575 | VERIFIED |
| vent | 2.0 wide x 0.5 high (lintel 0.5 to 6.0); `size_m` 0.5 is interpreted as height | JSON:272-281 (cell 275-276, size 281); gd:18, gd:445-446, gd:449-450 | VERIFIED |
| window (giftshop) | 2.0 wide x 2.0 high glass, sill 0 to 1.0 | gd:448, gd:586-587 | INFERRED |
| turnstile gap | 2.0 m gap in a 2.2 m partition, gate 1.2 high | gd:481-482 (partition), gd:592-593 (gate), JSON:287-290 | INFERRED |
| 1 m doorway | NOT FOUND. Smallest opening is one 2.0 m cell | (search) | NOT FOUND |

### 3b. Wall heights per floor

| field | value | source (file:line) | status |
|---|---|---|---|
| ground walls | y 0 to 6.0 | gd:15, gd:427 | VERIFIED |
| upper walls | y 6.0 to 12.0 (base 6.0, height 6.0) | gd:435, gd:437 | INFERRED |
| parapets | y 6.0 to 7.2 | gd:19, gd:435, gd:437 | INFERRED |
| roof slab | y 11.7 to 12.0 (0.3 thick) | gd:410-411 | VERIFIED |
| roof edge | y 12.0 to 12.6, 0.3 thick | gd:471-476 | VERIFIED |
| staff partition | 2.2 m high, 0.2 thick | gd:481-482 | VERIFIED |
| rails (mezzanine void, stair) | 1.1 m high | gd:20, gd:458 | VERIFIED |

### 3c. Stairs (rise and run)

| field | value | source (file:line) | status |
|---|---|---|---|
| atrium stair rise / run | rise 6.0 m, run 8.0 m (z 28 to 36) | gd:493 | INFERRED |
| atrium stair slope | 36.87 deg (atan 6/8) | gd:488-489 comment | VERIFIED |
| back stair flight rise / run | 3.0 m / 4.0 m per flight (two flights, landing at y 3.0) | gd:495, gd:500, gd:502 | INFERRED |
| treads and risers | NOT FOUND. Level stairs are ramps with no step count | gd:493-502 | NOT FOUND |

### 3d. Street, sidewalk, kerb

| field | value | source (file:line) | status |
|---|---|---|---|
| street room | rect cols 0-39, rows 20-27 (x 0 to 80, z 40 to 56), ground, outdoor | JSON:35-41 | VERIFIED |
| street surface | flat slab top at y 0.0 | gd:16, gd:357-359 | VERIFIED |
| kerb | NOT FOUND (no kerb boxes or sweep in JSON, gd or README) | (search) | NOT FOUND |
| sidewalk | NOT FOUND | (search) | NOT FOUND |
| gutter, road camber | NOT FOUND | (search) | NOT FOUND |
| back exit zone on street | `Exit_long_way` x 76 to 80, z 40 to 56, y 0 to 3 | gd:815 | INFERRED |
| design target: kerb | 0.15 m high (scale sheet), kerb 15 cm + 30 cm gutter, 2% camber (visual) | ART_DIRECTION_V2.md:71, ART_DIRECTION_V2.md:50 | VERIFIED |
| design target: sidewalk slab | 60 x 90 cm | ART_DIRECTION_V2.md:41 | VERIFIED |
