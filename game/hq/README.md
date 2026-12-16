# game/hq: "The Daily Caper" (walkable 4-player home base)

Design: `docs/design/HQ_BRIEF.md`. Data: `game/meta/` (`Meta`, `HqTree`, `Cosmetics`, `Trophies`). Placeholder art level (chamfered boxes,
lathes, procedural real-scale textures); every missing asset is a `TODO asset:` comment next to the piece.

## Load it (main.gd, exactly one line)

In `game/main.gd` add to the `LEVELS` dictionary: `"hq": "res://hq/hq.tscn",`  then run with `--level=hq` (host: `-- --host --level=hq`).
That is all that is needed to walk around, use the stations and take photos. Without a network it also runs (`godot --path game res://hq/hq.tscn`).

## Controls

E at a station (prompts are exactly the brief's): van "E: Pick a job", Editor's Desk "E: Spend Fame", Wardrobe "E: Change your look",
chalkboard "E: Check crew records", lectern "E: Read the back issues", crate "E: Crack it open". Panels close with Esc.
Ledger: A / D flip a page (0.4 s), hold to riffle, E or Esc leaves.
Photo mode: P toggle, WASD + R/F move (6 m radius), hold right mouse to look, wheel FOV (20-90), Z/X roll (+-30), 1-8 poses, V filter
(None, Newsprint, Mugshot, Instant, Night Edition), G masthead stamp, T look at camera, Enter/Space shoot (saves `user://photos/CAPERS_YYYY-MM-DD_HHMMSS.png`).

## Hookups for the main thread (one-liners)

1. After a heist: `var results := Meta.submit_run(report)` then, once the HQ scene is loaded, `hq.on_heist_returned(results)`
   (runs the press 10 s, radio sting, parks the crate for the rarest new trophy, which `E` opens with the reveal sequence).
2. The van: connect `hq.job_selected(player)` (emitted on the host) to the job/level picker; it is only a signal, nothing starts by itself.
3. Panels are local UI per peer and write the local profile via `Meta.hq_buy` / `Meta.equip`; the host's display state is
   `HqState.from_profile(Meta.profile())` pushed with `hq.sync_state(state)` (RPC `_receive_state`, no-op without a network).
   Call `hq.sync_state(HqState.from_profile(Meta.profile()))` on the host after `Meta.load_profile()` and when a peer joins.
4. Sound hooks (signals, no audio assets yet): `Delighters.radio_sting_played(kind)`, `TrophyRoom.bell_rang`, `TrophyRoom.flashbulb_fired`, `Scrapbook.rustle`.
5. Lighting: `World._ready` applies the default `LevelLighting` rig for level name "hq"; Hq tunes its ambient down (`_tune_lighting`). A dedicated `hq` rig in `render/` would be better.

## Files

| File | Job |
|---|---|
| `hq.tscn` / `hq.gd` (`Hq extends World`) | scene, stations, panels, state sync, reveal, ledger reading mode |
| `hq_greybox.tscn` | script-free base (Players, Spawner, SpawnPoints) so tests can load it without autoloads |
| `hq_layout.gd` | zone rects, spawn points, kelvin colours |
| `hq_builder.gd`, `hq_props.gd`, `hq_surf.gd`, `hq_mats.gd` | shell (0.3 m two-skin walls, openings, casings, skirting, dado, cornice, slabs), furniture, mesh/collider accumulator, materials |
| `hq_station.gd`, `hq_door.gd` | interactable stations, vault sliding door |
| `trophy_room.gd`, `parts_model.gd` | vault placement by rarity, plaques, tags, reveal |
| `scrapbook.gd`, `page_art.gd`, `drying_line.gd` | ledger with page turning, page rendering, drying line |
| `fusion_book_board.gd` (`FusionBookBoard`) | the Fusion Book wall board on the Morgue west wall: one card per recipe in `fusions/defs`, found ones show name / powers / "Discovered by" / date / uses (profile key `fusion_book`, `game/moments/fusion_book.gd`), the rest are "???" silhouettes. Local view, redrawn by `Hq.refresh_local`. Screenshot: `hq/tools/screenshot_fusion_book.gd`. Test `test_hq_fusion_book.gd`. |
| `photo_mode.gd`, `photo_filter.gdshader` | photo mode |
| `hq_panels.gd`, `hq_state.gd`, `delighters.gd` | local panels, host display state, the five delighters |
| `tools/screenshot_hq.gd` | the 4 shots in `docs/screenshots/hq/` |

![fusion book](../../docs/screenshots/features/hq_fusion_book_wall.jpg)

Tests: `game/tests/test_hq_fusion_book.gd`, `game/tests/test_hq_scene.gd`, `test_hq_trophy.gd`, `test_hq_photo.gd`, `test_hq_scrapbook.gd`.
Screenshots: `xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1600x900 -s res://hq/tools/screenshot_hq.gd -- /abs/out`.

## Placeholder / not done

* Press, van, radio, mugs, cake, pigeon, tubes, crate, trophies and hats are box/lathe/primitive stand-ins (`TODO asset:` comments).
* Audio: press bell, paper rustle, press loop, radio cheer and sad-trombone stings (signals exist, nothing plays).
* Poses 1-8 reuse the existing crew clips (jump, idle, high_five, power_up) frozen at a frame; sit is a model drop. Needs dedicated clips.
* Mugshot filter draws the height chart ticks only (no numbers). Photo mode was not exercised in a live render, only its maths and shader load.
* Reveal timeline, panels and photo capture were not driven with real key input; ledger page art renders (see screenshot) but the 0.4 s leaf animation was not visually checked.
* Mezzanine stairs and roof stairs use ramp collision; the roof is reached by the stair along the Loading Dock west wall.
* Mirror is a tinted box (no planar reflection), skyline is boxes with lit windows.
