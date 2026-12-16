# CAPERS: Art Direction V2 ("no more blocks")

Verdict being answered: "it looks very robloxy and like everything is made out of blocks... the characters are not blocks but normal people."
Scope: environment only. The heroes (`docs/screenshots/crew/`) are the quality bar: organic silhouettes, 2K PBR, layered cloth, about 38k tris each. The world must look like it was built for them. Gameplay boxes (collision, groups, navmesh) do not change; only what is drawn changes.
Shot names below refer to `docs/screenshots/render/*.jpg` (R) and `docs/screenshots/env/*.jpg` (E). Every acceptance check is a re-render from the same camera.

## 1. Diagnosis: why it reads as blocks

| # | Cause | Where you can see it |
|---|---|---|
| D1 | **Every silhouette is an extruded box.** Rooflines are razor-straight, buildings are single prisms, no parapets, setbacks, cornices or roof clutter. | R/street_front (whole city is cuboids), E/06_slice_street, R/street_hero roofline |
| D2 | **Walls have no thickness or depth.** Windows are flush stickers on the brick, openings have no reveal, frame, sill depth or lintel. The museum entrance is a hole in a wall with two thin posts and a plank on top. | E/01_entrance, R/street_hero, E/02_street |
| D3 | **Wrong real-world scale in the materials.** Bricks read about 40-50 cm long (real: 21.5 x 6.5 cm). Checker floor tiles are about 2 m (real: 45-60 cm). Vault wall panels repeat every 1 m with no hierarchy. Oversized modules are the classic toy cue: the heroes look like dolls beside them. | E/01_entrance, R/atrium, R/gallery, E/05_vault_door |
| D4 | **90-degree knife edges everywhere.** No bevel catches a highlight, so nothing reads as stone, wood or metal with mass. | E/05_vault_door corners, R/atrium mezzanine edge, crew_lineup kerb |
| D5 | **Placeholder primitives left in view.** Flat green/yellow/purple floor quads, a red capsule, a white lit box, red crates, coloured cubes floating on plinths, a yellow sphere as the prize, a red/green box as a switch. | crew/player_view (white box on green slab), E/06 (yellow slab + orange post), R/atrium (purple quad, red pill), R/vault, E/05 |
| D6 | **The statue is a toy.** Capsule limbs, sphere head, no anatomy, no drapery folds: a 10 m action figure in the hero room. | R/atrium |
| D7 | **Stairs and mezzanine are not architecture.** The stair is one diagonal red beam with no treads, stringer or balustrade. The mezzanine is a slab with rib beams, no columns under it and no railing on it. | R/atrium right side, R/gallery left |
| D8 | **Big empty rooms with small things.** 30 m gallery, tiny paintings hung on a bare wall, no pilasters, no door casings, wainscot is a flat dark band. Ceilings are a uniform grid of white-clipping rectangles (office lighting, not a museum). | R/gallery, R/atrium |
| D9 | **Street is a flat plane.** Kerb has almost no height, road has no camber, gutter, drain, manhole, patch or crack. Sidewalk slabs are one size, clean, edge to edge. | E/02_street, R/street_walk, crew/player_view |
| D10 | **Vehicles, trees and lamps are low-poly.** Cars are faceted boxes with flat paint; tree crowns are blobs of 30 cm leaves on straight cylinder trunks (broccoli from above); lamps are a stick with a box. | R/street_walk (van left), E/06 (taxi, trees), E/02 |
| D11 | **Texel density mismatch.** Heroes: over 1000 px/m. World: 512 px over 2-4 m, about 130-250 px/m, visibly pixelated and moire-prone. Shop-side buildings are untextured navy. | crew_lineup (hero vs wall behind), R/street_front (brick moire), E/02 right side |
| D12 | **Lighting flattens form.** Heavy blue fog washes the scene to one hue, blacks crush on the shop side, emissive panels clip to white, almost no contact shading where walls meet floors or props meet ground, so objects float. | E/01_entrance, E/06, E/02 left, R/gallery ceiling |

## 2. Target look

A stylized-realistic night heist: believable, slightly heightened architecture with real construction logic (things are thick, framed, joined and worn), built at true human scale, with shapes pushed 10-15% chunkier than life so they read from a third-person co-op camera. Materials are physically plausible and hand-art-directed, never noisy. Light is theatrical: cool moon and wet reflections outside, warm pooled practicals inside, with the objective always the warmest thing in frame. If a hero stands next to a door, a car or a column, it must look like the same sculptor made both.

References (qualities, not titles):
1. **Beaux-arts city museum at night**: limestone portico with fluted columns and a pediment, bronze doors, deep window reveals, heavy cornice, uplit facade.
2. **Rain-slick prewar downtown block**: brownstone and brick walk-ups with stoops, fire escapes, awnings, basement railings, cast-iron lamps, steam from manholes, neon reflected in the gutter.
3. **Grand gallery interior**: tall panelled walls with skirting, dado, picture rail and deep plaster cornice; herringbone or small-module marble; pools of picture light with dark between them; a sweeping stair with turned balusters and a brass handrail.
4. **Animated superhero feature film sets**: realistic materials on confidently simplified forms, soft rounded edges, strong colour separation between warm and cool, clean readable clutter.
5. **Heist-film vault**: a monumental round door with exposed bolts and gearing, brushed steel with fingerprints and scuffs, deposit-box walls, hard overhead pools and deep shadow.

## 3. Prioritized fix list

P0 = do first (biggest change in "blockiness" per hour). Acceptance = visible in the named shot at 1280x720.

| # | P | Fix | OWNER | Acceptance (screenshot-checkable) |
|---|---|---|---|---|
| F1 | P0 | **Scale audit of all tileables.** Brick 21.5 x 6.5 cm with 1 cm mortar; marble tile 60 cm (checker stays, module shrinks); sidewalk slab 60 x 90 cm; vault panels 1.2 x 2.4 m with ribs. Tileables regenerated at 1K with 2 m repeat (512 px/m). | CLAUDE | E/01: at least 25 brick courses between sidewalk and the top of a hero's head. R/atrium: a hero's foot spans about half a tile, not a sixth. No moire in R/street_front. |
| F2 | P0 | **Remove placeholder primitives.** Zones become a worn painted road stencil (mesh decal) plus a soft light shaft; pickups get a proper pedestal with glass dome; switch/lever, prize, crates and van become assets (section 4). | CLAUDE (zones), GPT (props) | No flat single-colour quad, capsule, cube or sphere in any of the 12 shots. |
| F3 | P0 | **Interior moulding stack on every museum wall** (profile sweeps, section 5): skirting 18 cm, panelled dado to 1.0 m, chair rail, picture rail at 3.2 m, plaster cornice 35 cm with 25 cm projection. Mitred at corners, continuous across 2 m seams. | CLAUDE | R/gallery, R/atrium: five distinct horizontal bands with highlights and shadow lines; no visible 2 m seams; wall-ceiling junction is a profile, not a 90-degree line. |
| F4 | P0 | **Wall thickness at openings.** Every door gets a casing (architrave, 20-30 cm reveal, threshold); every window a stone surround, sill projecting 8 cm, glass recessed 15-20 cm. | GPT (casing/window units), CLAUDE (placement, reveal cut) | R/street_hero: each window casts a visible shadow line into its own reveal and under its sill. E/05: vault opening has a steel collar at least 30 cm deep. |
| F5 | P0 | **Museum entrance portico.** Steps, four fluted columns on plinths, entablature, pediment, bronze double doors, flanking lanterns, banners as cloth with folds. Limestone base course on the museum facade instead of brick to the ground. | GPT (asset), CLAUDE (fit, lights) | E/01: columns at least 60 cm in diameter with base and capital; pediment breaks the roofline; no flat orange rectangle. |
| F6 | P0 | **The Collector statue re-sculpt.** Heroic marble figure with anatomy, deep drapery folds in the cape, readable face, brass crown, on a stepped inscribed plinth. Fits the existing collision envelope. | GPT | R/atrium: no primitive (capsule, sphere, cylinder) is recognisable; cape shows at least 6 fold shadows; passes a squint test as a real museum sculpture. |
| F7 | P0 | **Stairs and mezzanine.** Per stair run: treads with 3 cm nosing, closed stringers, turned balusters at 12-15 cm centres, newel posts, continuous handrail; underside soffit. Mezzanine edge gets a fascia, the same balustrade, and columns under it at 4-6 m centres. | CLAUDE (generator), GPT (baluster, newel, column) | R/atrium: individual treads countable; balustrade on stair and whole mezzanine ring; at least 4 columns visibly carrying the mezzanine. |
| F8 | P0 | **Lighting de-toy pass** (details section 3a). | CLAUDE | E/01, E/06: far buildings keep local colour (not a single blue). R/gallery: no ceiling panel is pure white; walls between picture lights fall to dark. A dark contact line under every prop and at every wall base. |
| F9 | P1 | **Bevels.** Chamfer exposed convex edges of merged chunk meshes (3 cm interior, 5 cm exterior, weighted normals); stone corners get quoins or a rounded corner piece; all GPT assets ship with bevelled edges. | CLAUDE | E/05, R/atrium: every outside corner shows a thin highlight or soft gradient; zero pixel-sharp silhouette corners within 10 m of camera. |
| F10 | P1 | **Street geometry.** Kerb 15 cm high with bullnose and 30 cm gutter strip; road cambered 2% (visual only, max 6 cm, collision stays flat); dropped kerbs at crossings; tree pits with grates; manholes, drain grates, tar patches, cracks, worn lane paint, oil stains and leaf litter as mesh decals. | CLAUDE (geometry, decals), GPT (grate/manhole textures in decal atlas) | E/02, R/street_walk: kerb face visibly catches lamp light; at least 6 distinct ground details in frame; lane lines are broken/worn, not perfect vectors. |
| F11 | P1 | **Facades with depth.** Three-part facades: ground floor (shopfront bays with recessed doors, stall risers, fabric awnings), body (window bays, string courses, drainpipes, fire escapes or juliet balconies on about a third of bays), top (bracketed cornice, parapet). Shop side gets real materials (painted brick, stucco, stone). Alternate building heights by plus or minus 1 storey and step some fronts back 0.3-0.6 m. | GPT (kit), CLAUDE (placement rules) | R/street_hero, E/02: roofline is not one straight line; at least 3 facade elements project more than 30 cm and cast shadows on the wall; no untextured navy surface. |
| F12 | P1 | **Vehicles.** Replace all procedural cars with smooth-bodied assets: curved glass, wheel arches, separate wheels, lights with lenses, clearcoat paint, wet-look roughness. | GPT | R/street_walk, E/06: no faceted body panel; windscreen shows a reflection gradient; tyres are round at 5 m. |
| F13 | P1 | **Vegetation.** Trees with tapering, forking trunks and visible branches, leaf clusters 6-10 cm per leaf, crown with gaps and sky showing through; planters and hedges. Alpha-to-coverage, wind kept. | GPT (mesh, atlas), CLAUDE (shader, MultiMesh) | R/street_hero: trunk forks at least twice; single leaves not readable beyond 8 m; from E/06 crowns look irregular, not spheres. |
| F14 | P1 | **Ceilings.** Gallery: deeper coffers (30 cm) with egg-and-dart style inner moulding, light only from 1 in 4 coffers plus chandeliers and picture lights. Atrium: skylight with a lantern upstand and steel trusses, ceiling rose at each chandelier. Vault: exposed ribs, ducts, cable trays. | CLAUDE (layout), GPT (rose, truss node, chandelier) | R/gallery: emissive area cut by at least 70%; coffers show inner shadow. R/atrium: skylight has visible depth (upstand), not a flat window in a plane. |
| F15 | P1 | **Columns, pilasters, arches.** Pilasters every 4-6 m on long walls, engaged to the cornice; arched openings between major rooms (arch dressing over the rectangular collision opening); free columns in atrium and lobby. | GPT (assets), CLAUDE (rhythm rules) | R/gallery: long walls are divided into bays by at least 5 pilasters; at least one arched portal visible. |
| F16 | P1 | **Break the 2 m grid.** Rugs and runners, benches, stanchion lines, plinths with busts, planters, wall sconces, signage, floor inlay borders (a darker marble band 60 cm from walls and a medallion at room centres), baseboard grime, scuffs. Paintings 1.2-3 m wide in deep gilded frames, centres at 1.6 m, grouped in salon hangs. | CLAUDE (layout, inlay), GPT (props) | R/gallery: no 6 x 6 m floor area without an object or inlay; floor shows border and medallion; at least 3 painting sizes. |
| F17 | P1 | **Vault.** Monumental round door with collar, hinge, bolts and wheel; deposit-box walls; pedestal with glass and a real prize object; floor with a drain trench and bolted plates. | GPT (door, boxes, prize), CLAUDE (layout) | E/05: door has at least 40 cm of visible depth and reads as a separate machine, not a texture. R/vault: walls show 2 scales of detail (panels and boxes). |
| F18 | P2 | **Skyline and rooftops.** Mid-ground blocks get parapets, water towers, stair bulkheads, HVAC, antennae; far skyline gets setbacks and crowns (shader or 6-8 shapes instead of prisms). | CLAUDE (skyline), GPT (rooftop set) | R/street_front: fewer than half the visible roofs are a flat empty rectangle. |
| F19 | P2 | **Character-environment scale lock.** One scale sheet (below) enforced by a test scene with a 1.8 m hero beside each asset. | CLAUDE (scene), GPT (compliance) | A new shot `scale_lineup.jpg`: hero beside door, car, bench, lamp, column, stair; door head 25-35 cm above the hero's head; car roof at chest-to-shoulder; handrail at hip. |

### 3a. Lighting and post choices (F8 detail, CLAUDE)
- **Fog:** cut global density by about half, use height fog below 6 m and volumetrics only in light cones (lamps, skylight). Fog colour neutral grey-blue, sun-scatter tinted warm, so distance desaturates rather than turning blue.
- **Exposure:** fixed manual exposure per zone (street, interior, vault), no auto-exposure pumping. Emissive panels at or below 2.5 nits-equivalent multiplier so AgX rolls them off to cream, never white. Fewer, warmer, lower lights; let 30% of each room fall below mid-grey.
- **AO and contact:** SSAO radius 0.6-0.8 m, intensity up, plus a short-range pass feel via horizon 0.06; SSIL kept at half res. Godot 4 has no per-light contact shadows, so add (a) soft blob/box AO mesh decals under every prop, car, column base and along wall bases, (b) lower shadow normal bias on the 8 shadowed lights, (c) a capsule shadow decal under each hero.
- **Grade:** keep AgX. Add a mild filmic LUT: neutral whites, teal only in shadows, warm highlights, blacks lifted to about 2%. Saturation in props and heroes, not in fog.
- **Scale cues in light:** practicals at human heights (sconces 2.0 m, picture lights, lanterns at the door, lit shop interiors at eye level). Street lamps 7-8 m with 12 m pools that overlap slightly.
- **Camera:** gameplay FOV 70-75 degrees; screenshots at the same FOV (the current wide-angle shots exaggerate emptiness).
- **Reflections:** SSR stays on wet asphalt; add box-projected probes to the gallery and vault so marble and steel reflect the room, not the sky.

### 3b. Scale sheet (all assets and code)
1 unit = 1 m. Hero 1.80 m. Door leaf 0.95 x 2.15 (grand doors 1.2 x 3.0 per leaf). Handle and handrail 1.0 m. Skirting 0.18, dado 1.0, picture rail 3.2. Stair riser 0.17, tread 0.29. Kerb 0.15. Bench seat 0.45. Sedan 4.6 x 1.85 x 1.45. Street lamp 7.5. Street tree 8-10. Brick 0.215 x 0.065. Interior floor tile 0.6. Chunkiness rule: profiles and edges may be up to 15% thicker than life, overall dimensions may not.

## 4. GPT asset list (Meshy + Blender)

**Delivery rules (all assets)**
- Path `game/assets/models/env/<set>/<name>.glb` plus `<name>.meta.json` (`bounds`, `pivot`, `tris` per LOD, `collision`: list of boxes as centre/size/rotY, `footstep`: wood|metal|soft|default). Collision is built in code from the JSON on every peer (decor layer 5), so do **not** embed `-col` meshes.
- Metres, Y up, front faces glTF +Z, transforms applied. Pivot: ground centre for free-standing props; bottom centre of the back plane for wall-mounted and facade pieces; modular pieces are exactly 2.000 or 4.000 m wide and tile without gaps.
- Textures: albedo (de-lit, no baked light or AO), normal (OpenGL, Y+), ORM packed, optional emissive. PNG source, max sizes below. Sets share one atlas. Glass is a separate material slot named `glass`; tint masks in a slot named `paint`.
- Mesh: quads retopologised then triangulated, bevelled edges, weighted normals, no interior faces, no n-gons, watertight where it matters. LODs as meshes `<name>_LOD0/1/2` (about 100% / 45% / 15%); assets under 3k tris ship LOD0 only (Godot auto-LOD handles them).
- Collision proxy: 1-6 boxes, never convex hulls. Anything above 3 m needs no collision.
- Claude publishes `docs/art/FIT_SHEET.md` first (exact opening sizes, statue envelope, stair runs, vault opening). Fit-critical assets wait for it.

**Shared Meshy style paragraph (paste before every prompt)**
> Stylized-realistic game asset for a night-time superhero heist game, same look as a modern animated superhero film: realistic PBR materials on clean, slightly chunky forms, softly bevelled edges, true real-world proportions, crisp readable detail, subtle wear in crevices and on edges. Neutral studio lighting, no baked shadows, no background, single object centred, symmetrical where the object is. Not low-poly, not voxel, not blocky, not toy-like, not cartoon, no text, no logos.

**First batch (highest impact)**

| # | Asset (set) | Tris LOD0 | Texture | LODs | Collision | Per-asset prompt line |
|---|---|---|---|---|---|---|
| A1 | `collector_statue` (hero) | 60k | 2K | 3 | existing boxes | "Colossal white Carrara marble statue of a vain masked villain-king, arms raised in triumph, heavy cape with deep sculpted folds, polished brass crown and belt, classical heroic anatomy, on a stepped black-and-gold marble plinth with an engraved plaque." |
| A2 | `museum_portico` (hero) | 35k | 2K | 3 | steps + 4 column boxes | "Beaux-arts limestone museum entrance portico: four fluted Ionic columns on plinths, entablature and triangular pediment with carved relief, wide stone steps, tall bronze double doors with glass panels, two wrought-iron lanterns." |
| A3 | `sedan_a` (vehicles) | 22k | 2K | 3 | 2 boxes | "1990s four-door city sedan, smooth curved body panels, glossy clearcoat paint, chrome trim, detailed wheels and tyres, clear glass, headlight and tail-light lenses, slightly rain-wet." (paint as tint mask; 6 colours in code) |
| A4 | `box_van` (vehicles) | 24k | 2K | 3 | 2 boxes | "White laundry delivery step-van, rounded cab, roll-up rear door, side panels with rivets, steel bumpers, worn tyres, light road grime along the sills." |
| A5 | `street_tree_a/b` (vegetation) | 12k | 2K atlas | 3 (LOD2 = crossed cards) | trunk box | "Mature London plane street tree trunk and branch structure without leaves, tapering mottled bark, trunk forking into five main limbs, natural asymmetry." (leaf clusters added by Blender script from a leaf atlas; green and rust variants) |
| A6 | `streetlamp_iron` (street) | 5k | 1K | 2 | pole box | "Victorian cast-iron street lamp, fluted column with ornate base, curved swan-neck arm, glass lantern head with brass cap, dark green-black paint with chipped edges." |
| A7 | `classical_kit`: column 4 m, column 6 m, pilaster, arch surround, door casing (interior) | 2-8k each | one 2K atlas | 2 | column box | "Cream limestone Ionic column with fluted shaft, moulded base and scroll capital." / "matching flat pilaster" / "matching round-headed arch surround with keystone" / "matching panelled door architrave with cornice hood". Shaft separable so height can stretch. |
| A8 | `facade_kit_a`: sash window unit, tall arched window, entry door with stoop, shopfront bay 4 m with awning, cornice 2 m, string course 2 m (facade) | 1-6k each | one 2K atlas | 2 | stoop, awning posts | "Prewar New York brick-and-brownstone building facade piece: [piece], deep reveal, carved stone surround and projecting sill, painted timber frame, weathered." Awning: "striped canvas shop awning with scalloped valance and iron arms". |
| A9 | `stair_kit`: baluster, newel post, handrail 2 m, tread with nosing (interior) | 0.3-1.5k each | one 1K atlas | 1 | none (code) | "Turned dark walnut stair baluster with brass collar." / "square panelled newel post with brass ball finial" / "moulded walnut handrail section" / "white marble stair tread with bullnose edge and brass stair rod". |
| A10 | `vault_door` (hero) | 25k | 2K | 3 | collar boxes | "Massive circular bank vault door, 3 m diameter, brushed stainless steel, ring of chromed locking bolts, central spoked brass handwheel with gearing, heavy hinge arm, thick stepped steel door frame collar." Door leaf and frame as separate nodes, pivot on the hinge. |
| A11 | `museum_set`: display case, plinth, pickup pedestal with glass dome, bench, stanchion + rope, chandelier, wall sconce, gilded frame x3 (interior) | 0.5-8k each | one 2K atlas | 2 | 1 box each | "Museum [piece], polished brass and dark marble, bevelled glass, red velvet." Chandelier: "tiered crystal and brass chandelier with candle bulbs". Frames: "ornate carved gilded picture frame, empty". |
| A12 | `street_set`: bench, litter bin, fire hydrant, bollard, newspaper box, traffic cone, mailbox, parking meter, tree grate, manhole cover (street) | 0.3-3k each | one 2K atlas | 1-2 | 1 box each | "City street [piece], painted cast metal, chipped paint, rust at the base, rain-wet." |

**Later**
| Asset | Tris | Tex | LODs | Notes |
|---|---|---|---|---|
| `suv_a`, `taxi`, `police_car`, `hatchback` | 22k | 2K | 3 | same rules as A3 |
| `facade_kit_b`: fire escape storey 4 m, juliet balcony, drainpipe, AC unit, parapet 2 m, bracketed cornice, basement railing, roller shutter, neon sign frames | 0.5-7k | one 2K atlas | 2 | fire escape pivots on wall plane; no collision (above 3 m) |
| `rooftop_set`: water tower, HVAC unit, stair bulkhead, vent, antenna, skylight lantern | 1-6k | one 2K atlas | 2 | water tower is the skyline hero |
| `vault_set`: deposit-box wall panel 2 m, steel rib, gold bar pallet, prize artefact, pedestal, keypad, lever, security camera, laser emitter | 0.3-5k | one 2K atlas | 2 | prize artefact gets its own 1K |
| `sculpture_set`: 3 marble busts, 2 small bronzes, urn | 4-8k | one 2K atlas | 2 | on A11 plinths |
| `decor_set`: potted palm, planter hedge, ottoman, reception desk, ceiling rose, truss node, velvet curtain, banner cloth | 1-6k | one 2K atlas | 2 | curtain and banner sculpted with folds |
| `doors`: museum double door, service door, glass lobby door | 2-4k | 1K | 1 | leaf separate, hinge pivot |
| `clutter_set`: bin bags, cardboard boxes, crates, pallets, newspapers, bottles | 0.2-1.5k | one 1K atlas | 1 | physics-free dressing |
| `debris_set` (Act 3): rubble chunks, broken column drum, ceiling slab | 0.5-3k | one 1K atlas | 1 | |
| `decal_atlas_street`, `decal_atlas_interior` (textures only) | - | 2K each | - | cracks, tar patches, oil, puddle edges, drain stains, leaves, worn paint stencils, posters; scuffs, grime, floor medallion |
| `trim_sheet_interior`, `trim_sheet_exterior` (textures only) | - | 2K each | - | horizontal strips: wood panel, gilded ovolo, plaster cornice, brass, marble band; limestone ashlar, brownstone, cast iron. Claude supplies the strip layout. |

## 5. Claude code list

**5.1 Principle.** The boxes stay as the skeleton. A new visual layer, `ArchKit` (in `game/art/dress/`), reads the same box list and room classification `surface_dresser.gd` already produces, and adds architecture on top. Visual geometry may sit up to 8 cm proud of a collision face below 3 m (invisible to gameplay), and may project freely above 3 m. Anything that projects more below 3 m gets a decor box through `DecorCollision` (layer 5) on all peers. Never move, resize or re-group a gameplay body.

**5.2 Components**
1. **Wall-run extraction.** Merge coplanar 2 m wall faces into runs (start, end, height, inside/outside, room type, openings). Find convex and concave corners and openings (door, window, arch). This single data structure feeds everything below and the fit sheet.
2. **Profile sweeps (mouldings).** 2D profiles (skirting, chair rail, picture rail, cornice, kerb bullnose, parapet cap, string course, mezzanine fascia, handrail) extruded along runs, mitred at corners, stopped at casings. UV mapped to trim-sheet strips. Baked into the chunk mesh with one trim material per chunk. This removes 2 m seams by construction.
3. **Kit placement.** Rule tables per room and facade type place GLB pieces by rhythm, not by cell: pilasters every 2 or 3 bays aligned to run centres, casings at openings, columns under mezzanine edges, window units on facade bays, awnings on shop bays, fire escapes on a seeded third of bays. Seeded by level name so all peers match. MultiMesh per piece per 24 m chunk.
4. **Reveal builder.** For each opening, generate jamb, head and sill quads to a depth of 20-30 cm inside the wall thickness, and push the glass plane (existing interior-mapped panes) back into it.
5. **Chamfer pass** in the chunk merger: bevel exposed convex edges (two segments), write convexity to vertex colour R and wall-base proximity to G for the wear shader.
6. **Stair generator.** From each stair box run: treads with nosing, risers, stringers, soffit, balusters and newels (MultiMesh), swept handrail. Same generator makes mezzanine balustrades.
7. **Street builder.** Kerb and gutter sweep along the road edge, cambered road visual mesh, dropped kerbs, tree pits; skyline setbacks and crowns.
8. **Asset registry.** `EnvAssets.get(name)` loads GLB + meta.json, wires LOD visibility ranges with hysteresis, hands collision boxes to `DecorCollision`, falls back to the current `PropFactory` mesh when a GLB is missing, so GPT assets drop in without code changes.

**5.3 Shaders**
- `surface_pbr.gdshader` (replaces plain triplanar): triplanar base at 512 px/m + detail normal at 4x frequency fading out by 8 m + low-frequency macro tint and roughness variation (kills visible repeats) + vertex-colour edge wear (R: lighter, rougher, chipped) + base grime and damp gradient (G and world Y) + rain wetness mask on upward faces outdoors.
- `trim.gdshader`: UV-mapped trim sheet with the same wear inputs.
- `mesh_decal.gdshader`: alpha-blended, depth-offset quads from the decal atlases, baked per chunk (static). Real `Decal` nodes only where projection over uneven geometry is needed (puddle edges on kerbs, blood-red alarm stencils).
- `ao_blob.gdshader`: multiply-blend soft box/ellipse for contact shading under props and along wall bases.
- Foliage: switch leaf cards to alpha-to-coverage with MSAA, two-sided with subsurface tint, keep wind.
- Car paint: clearcoat + flake-free tint mask; glass with fresnel and rain streak normal.

**5.4 Order of work**
1. Fit sheet + scale sheet + `scale_lineup` test scene (unblocks GPT; half a day).
2. F1 scale audit and F8 lighting pass (zero new assets; biggest immediate change).
3. Wall-run extraction, profile sweeps, chamfer pass (F3, F9), kerb and road (F10).
4. Asset registry; swap in first-batch GLBs as they land (F5, F6, F12, F13, F17).
5. Kit placement and reveals (F4, F11, F15), stair generator (F7).
6. Decals, inlays, clutter, ceilings (F10, F14, F16).
7. Skyline and rooftops (F18), final per-room light polish, perf pass, re-render all 12 shots side by side with today's.

## 6. Performance guardrails

Existing budget stands (1,500 draw calls, 2 M visible tris, 100+ FPS on the 4060 laptop at High). Changes and limits for V2:
- **Triangles:** environment at most 1.1 M visible on High (heroes about 160k with LODs). Per-view caps: hero assets (statue, portico, vault door) one LOD0 at a time; vehicles at most 4 at LOD0; trees LOD0 within 20 m only.
- **LOD distances** (visibility ranges with 2 m hysteresis): LOD0 to 18 m, LOD1 to 45 m, LOD2 beyond; clutter and small street props culled at 40 m, interior small props at 30 m. Mouldings drop their fine profile (cornice to 3-segment profile) beyond 25 m via a second baked chunk LOD.
- **Draw calls:** mouldings, reveals, mesh decals and AO blobs are baked into chunk meshes: at most +3 surfaces per 24 m chunk (trim, decal, AO). Kit pieces are MultiMesh per piece per chunk. One atlas per set means one material per set. Art-stream target stays at or below 700 draw calls per viewpoint including shadow passes; fail the step if a viewpoint exceeds it.
- **Shadows:** mouldings, decals, balusters beyond 12 m, clutter under 0.3 m and all foliage LOD2 cast no shadows. Light caps from the bible unchanged (8 shadowed omni/spot on High).
- **Occlusion:** add `OccluderInstance3D` boxes generated from exterior and room-dividing walls so the museum interior is culled from the street and rooms cull each other. Do this before adding interior detail.
- **Textures:** raise the bible's 1K cap to: 2K for hero assets, set atlases, trim sheets and decal atlases; 1K for tileables and small sets; 512 for far-only assets. BC7 (albedo, normal as RG) and BC5/BC7 ORM, mipmaps on, anisotropy 4x. Total environment texture budget 1.0 GB VRAM on High (about 60 2K maps); Low preset loads half-resolution mips.
- **Transparency:** foliage and decals alpha-scissor or alpha-to-coverage, no alpha blend except mesh decals and AO blobs (sorted per chunk, no shadows, no depth write). Glass limited to 2 layers of overdraw in any view.
- **Real Decal nodes:** at most 32 in view, distance fade 25 m. **Volumetric fog** froxel size unchanged.
- **Process:** each step in 5.4 ends with `tools/shots.sh level_01 out 1600x900 --perf-log` and the `--no-art` delta recorded in `docs/PERFORMANCE.md`; `tools/run_tests.sh` stays green (decor collision test included). A step that costs more than 1.0 ms GPU frame time at the worst viewpoint gets its LOD distances cut before the next step starts.

## Self-check
- All 19 fixes have an owner and a criterion readable from a named screenshot.
- All 12 first-batch assets have tris, texture size, LOD count, collision and a paste-ready prompt line; pivot and scale rules are shared at the top of section 4.
- Nothing here changes collision, groups or navmesh; decor collision continues to come from code on every peer.
