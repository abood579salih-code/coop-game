# CAPERS UX direction: presentation, onboarding, movement feel

Written 2026-12-16 after the person's playtest ("HUD looks like slop", "felt lost", "holding shift n nothing working", "movement amateur").
Based on reading screenshots and code; the build was not run for this pass, so feel numbers in section 5 are targets to tune against, not measurements.
All sizes are for a 1920x1080 canvas (`stretch/mode = canvas_items`, `aspect = expand`).

## 1. Diagnosis

**D1. The HUD is debug text, not a HUD.** `docs/screenshots/crew/player_view.jpg`: top centre reads `RIDE_IN` (a raw enum from `Game.phase_name()` in `game/ui/hud.gd:_refresh_phase`), top left reads `Shots (host)`, bottom reads `[1] empty  [2] empty` (keys are really LMB/RMB; CONTROLS.md A4 says this line was replaced, but it is still in three screenshots). `hud.gd` is 80 lines: three labels and an FPS counter. Alarm is the string `ALARM 2`, the collapse timer is a bare number, the planted escape is `(escape: zipline)`.
**D2. Nothing says what to do or where.** There is no objective tracker and no waypoint anywhere in `game/ui/` or `game/input/`. The briefing (`level_01/story/screenshots/briefing.jpg`) lists five goals in a corner panel for a few seconds, then they are gone for the whole run. Pings are the only world markers and they are player-made.
**D3. Why Shift "did nothing".** Three causes, all real:
1. Sprint has no animation. `game/player/crew_visual.gd:_process` picks one of three clips: `idle`, `run`, `jump`. Walking (6 m/s) and sprinting (9 m/s, `feel/movement_tuning.gd`) play the same `run` clip at the same rate. The only tell is a 7 degree FOV kick (`player_camera.gd`), and there is no stamina bar, sound or prompt change.
2. Tutorial step 4 says `Hold SHIFT` but completes on `boom_up_for_good` (`tutorial_director.gd:88`): you must first press E on a small gold button (never mentioned in the hint), then get through a gate that closes after 2.5 s (`level_00.gd BOOM_OPEN`). Holding Shift at a closed gate does nothing.
3. Brenda's line for that step is "Henchmen do not sprint. It is not in the budget." The joke voice (a villain HR tape describing heroes) tells a new player the opposite of the instruction.
**D4. The tutorial is a checklist, not a level.** `1/18  Walk and look` (`level_00/screenshots/00_player_view_spawn.jpg`): 18 steps, 8 powers and comms systems, in a dark checkerboard box with no visible goal. The step counter, the caption panel and the yellow key chip are three different styles. Steps complete when *anyone* does them, so a second player learns nothing.
**D5. Three UI dialects on one screen.** Captions are a rounded translucent navy box (`story_captions.gd`, 18/24 px hard-coded), the briefing is a gold-outlined panel, moment cards are cream skewed banners in Bangers (`features/moment_vault.png`), the Fusion Book is flat cream cards. Only the moment card and the win screen (`screen_compare/win.jpg`, right side) feel like a comic. Font sizes are overridden per file instead of coming from `ui_theme/capers_theme.tres`.
**D6. Movement reads as cheap because of animation, not physics.** Three clips, 0.08 to 0.10 s crossfades, `ground_accel 70` (top speed in about 0.09 s), `turn_rate 14 rad/s`, no walk, sprint, stop, turn or land clips, no playback-rate matching, so feet slide at every speed except one.
**D7. Menu drops you in a list.** `game/ui/menu.gd:9` offers "Level 01" and "Level 00 ... (tutorial)" as rows; nothing routes a first launch into the tutorial or frames who you are and why you are here.

## 2. Presentation pillars and style spec

**Pillars**
1. **It is a comic you are inside.** Every piece of UI is a printed thing: panel, caption box, sticker, stamp, halftone. No translucent rounded rectangles.
2. **The crew's gear tells you, not the game.** Objectives arrive on a stolen henchman walkie-talkie; time is a wristwatch; alarm is the museum's own lights.
3. **One thing at a time.** One objective line, one prompt, one caption. Everything else is hidden until it changes.
4. **Every press answers.** Sound plus motion within 100 ms for every input, including failed ones.
5. **Readable at a glance by four friends shouting.** Shape first, colour second, text third.

**Grid and safe areas.** 12 columns, 24 px gutter. Safe margin 64 px sides, 48 px top and bottom (scale with a "HUD safe area" slider 90 to 100%). Zones: top left = objective (walkie); top centre = alarm / collapse only when active; top right = crew strip; bottom centre = captions (above) and interact prompt (crosshair + 96 px below centre); bottom right = power slots; left edge mid = chat feed. Centre 40% of the screen stays empty except crosshair, prompt and moment cards.

**Type (all OFL).** Display: **Bangers** (already in `ui_theme/fonts`), for titles, moment cards, numbers on timers. Labels and key chips: **Barlow Condensed** SemiBold/Bold (add), uppercase, +2% tracking. Body and captions: **Nunito** ExtraBold (already there). Sizes at 1080p: moment title 96, timer 72, objective line 30, caption text 32, caption speaker 22, prompt verb 28, key chip 24, slot key 20, crew name 20, nameplate in world 22, hint body 24, minimum anywhere 18. Every size is a theme type variation; delete all `add_theme_font_size_override` calls in UI code.

**Panels.** Comic caption box: `StyleBoxFlat`, cream `#fff4d6` or navy `#0f1a3a`, 4 px ink border `#0a0f24`, corner radius 0, hard shadow offset (6, 6) in ink at 100% (no blur), `skew = Vector2(-0.08, 0)` on headers only. One halftone shader (`ui_theme/shaders/halftone.gdshader`, dot grid by UV, 12% alpha) on panel backgrounds. Speech tails are a `Polygon2D`. No alpha below 92% on any panel that holds text.

**Colour.** Navy = ground. Cream = paper and all body text on navy. Gold `#f5b800` = the thing you should do now (objective, prompt key, waypoint). Red `#e63946` = danger only (alarm, guards, timer under 20 s, knockout). The four crew colours appear only on crew elements. No teal or cyan (see the PR #21 win screen). Text contrast at least 7:1.

**Icons.** One set, drawn as 2-colour stickers: solid fill, 4 px ink outline, 64 px master at 2x, one 2 px white inner highlight. Needed: 6 powers, 3 fusions, interact, revive, prize, exit (car, zipline, long way), lever, keypad, keycard, guard eye, ping kinds (4), walkie, watch. Keyboard/mouse glyphs as ink key caps from `Bindings.glyph()`; mouse buttons are a mouse silhouette with the button filled gold.

**Motion.** Appear: 160 ms, scale 0.85 to 1.0 with `TRANS_BACK, EASE_OUT`. Disappear: 100 ms fade, `EASE_IN`. Value change (cooldown ready, objective done): 220 ms punch to 1.12 and back. Stamps and moment cards: 2-frame "slam" (scale 1.6 to 1.0 in 90 ms) plus 4 px screen shake for 120 ms. Nothing loops except an active danger state (1 Hz pulse). Nothing moves for longer than 400 ms. Respect a "reduce motion" setting (fades only).

**Diegetic vs screen space.**
| Thing | Decision |
|---|---|
| Objective | Screen space, styled as a walkie-talkie with a paper label; a walkie model on the hero's belt lights when it updates |
| Collapse timer | Screen space wristwatch face top centre; the same watch on the hero's wrist glows red |
| Alarm | World first (museum lights go red, bells, guards' radios), plus a small meter |
| Powers | Screen slots, mirrored by the existing `power_gauntlet.gd` glow on the hero |
| Waypoints | Screen space markers pinned to world positions |
| Health / knockout | World: stars over the head, greyscale; no health bar |
| Tutorial hints | In the world as henchman training posters and floor arrows, plus one prompt chip |

**Sound per UI event** (route through `game/audio/audio_events.gd`, bus `UI`).
| Event | Cue |
|---|---|
| Objective new / done | walkie squelch + two-tone chirp / pen-tick and paper stamp |
| Prompt appears / hold complete | soft pop / rising ratchet, then clunk |
| Power ready / used / denied | gauntlet ding / per-power whoosh / dull thud (exists as the error sound) |
| Alarm step up / down | bell hit + brass stab per level / descending slide whistle |
| Collapse start, 20 s, 10 s | rumble + klaxon, watch tick doubles, heartbeat tick |
| Ping placed | pencil "tok", pitch by kind |
| Quick chat | speech-bubble pop |
| Caption line | none (voice or mumble only) |
| Menu move / accept / back | page flick / stamp / page turn |
| Knocked out / revived | cartoon bonk + birds / spring boing |

## 3. Elements to build (spec, then acceptance criteria a screenshot can prove)

**3.1 Objective tracker** (new `game/ui/hud/objective_tracker.gd`). Top left inside the safe margin, max 420 px wide. Header chip with walkie icon, one gold primary line (verb first, max 42 characters), up to two cream optional lines at 22 px with empty checkboxes, distance to the primary target right-aligned.
AC: phase enum text never visible; exactly one gold line; primary line fits one line at 1080p; completed line shows a strike and tick for 1.5 s then leaves; panel uses the comic box style.

**3.2 World waypoints** (new `game/ui/hud/waypoint_layer.gd`). One gold diamond sticker at the primary target with distance in metres below ("24 m"). Off screen: clamps to an ellipse 64 px inside the safe area and becomes an arrow pointing at it. Fades to 30% within 3 m and when the target is on screen and within 6 m. Optional objectives show small cream dots only while the walkie is held open (Tab).
AC: with the target behind the camera an arrow sits on the screen edge; distance text present; never more than one gold marker; no marker overlaps the crosshair zone (120 px radius).

**3.3 Interaction prompt** (rework `game/input/prompt_hud.gd`). Key cap + verb + noun ("E  TAKE STRETCH"), anchored 96 px under screen centre, plus a small key cap floating on the object itself within 4 m. Hold actions: a 56 px ring around the key cap filling clockwise in gold (shader `ui_theme/shaders/ring.gdshader`), replacing the `ProgressBar`. Blocked state: key cap greyed, reason in cream on red strip.
AC: no square brackets around keys; hold ring visible mid-hold; blocked prompt shows a reason; only one prompt on screen.

**3.4 Power slots.** Bottom right, two 96 px tilted sticker tiles (left -4 degrees, right +3), icon filling the tile, mouse glyph tab on the top corner, name on first pickup for 3 s only. Cooldown: radial dark wipe with seconds in Bangers 40. Empty slot: dashed outline with a faint plus, no word "empty". Fusion: tiles slide together under one gold banner with the fusion name.
AC: the strings `[1]`, `[2]`, `empty` never appear; glyph matches the real binding; cooldown shows both wipe and number; active power has a gold border.

**3.5 Alarm / suspicion.** Top centre, hidden at alarm 0. Three bell pips fill left to right in red; while any guard is suspicious of the local player, an eye icon over that guard fills (world space) and a directional wedge appears at the screen edge toward them.
AC: no text "ALARM n"; at alarm 0 the top centre is empty; pips equal `Game.alarm_level`; screen has a red vignette at max alarm.

**3.6 Collapse timer.** Top centre wristwatch, Bangers 72 `M:SS`, a ring that drains; under 20 s red and 1 Hz pulse; `(escape: x)` becomes an exit icon beside the watch and the waypoint target.
AC: shown only in GETAWAY; format `M:SS`; red under 0:20; exit icon present when an escape is planted.

**3.7 Crew strip and nameplates.** Top right, one row per teammate: colour dot, name (max 12 characters), two mini power icons, state icon (carrying prize, knocked out, in cell). No "(host)" in play (lobby only). World nameplates: 22 px, hidden for yourself, fade beyond 25 m, shown through walls at 50% only when the mate is knocked out or pinging.
AC: local player's own name is not floating over their head (it is in `player_view.jpg` and `moment_vault.png` today); knocked-out mate shows a revive icon in both strip and world.

**3.8 Pings** (restyle `ping_chat.gd` markers). Sticker icon by kind (guard red eye, item gold, mate colour, spot cream chevron) with the pinger's colour ring, 8 s life shown by the ring draining, same edge clamping as 3.2.
AC: no bare `Label3D` text; each ping shows whose it is by colour; off-screen pings clamp to the edge.

**3.9 Quick chat.** Radial wheel of six wedges at screen centre while T is held (number keys still work); release picks. Feed: left edge, max 3 lines, speech-bubble style with colour tail, 5 s each.
AC: wheel has six labelled wedges with numbers; feed never exceeds 3 lines; a bubble appears over the speaker.

**3.10 Captions** (one shared `game/ui/hud/caption_box.gd`, used by level 00 and 01). Bottom centre, bottom edge 120 px above the screen bottom, max width 60 characters, max 2 lines, 32 px Nunito on a navy comic box. Speaker: 64 px sticker portrait on the left edge and name on a coloured skewed tab (Auntie Static gold, Collector red, guards grey). Guard barks are not captions: they are speech balloons over the guard, with a small edge bubble if off screen. Queue rules stay as in `story_captions.gd`. Options: size 100/125/150%, background on/off.
AC: never more than 2 lines; speaker tab and portrait present; does not overlap prompt or slots; barks appear in the world.

**3.11 Tutorial hints.** One chip, top left under the objective: key cap(s) + 3 to 5 words ("HOLD  SHIFT  SPRINT"). Appears when the action first becomes useful, turns green with a tick when done, never returns once done twice. No "n/18" counter.
AC: at most one hint chip; it shows a key glyph, not prose; no step counter on screen.

**3.12 Pause and settings.** Full-screen navy with halftone, the hero's wanted poster on the left, menu as torn-paper tabs on the right: Resume, Controls (with a labelled keyboard/mouse diagram, not a list), Settings (Video, Audio, Accessibility), Leave. Banner "CREW IS STILL PLAYING" when online.
AC: controls diagram visible in one screen; current objective repeated at the top; theme styles only.

**3.13 Moment cards.** Keep the cream skew banner (`features/moment_*.png`); move it to the upper third (top edge at 14% height) so it never covers the hero or nameplates (it overlaps the "Shots" nameplate today), add halftone and ink border, 2.2 s on screen, max 44 characters of subtitle.
AC: card does not overlap the player character or any nameplate; uses the slam motion; one at a time.

**3.14 Damage and knockout.** Hit: 120 ms white flash on the hero, comic "POW" sprite at the contact point, 6 px shake. Spotted: "!" balloon over the guard with a sting. Knocked out: world goes 60% desaturated with a red vignette, stars orbit the head, centre card "KNOCKED OUT" with "Teammates see you" and a quick-chat shortcut; reviver sees the hold ring. Caught: cell bars wipe.
AC: knocked-out screenshot shows desaturation, card, and an arrow to the nearest teammate; the reviver's screen shows a revive marker on the body.

**3.15 Menus, briefing, results.** Title: adopt the logo-led layout from `screen_compare/title.jpg` (right) with the hero lineup from the left; buttons Play, Settings, Credits, Quit. Briefing becomes a full-screen 3-panel comic page (target, plan, catch) that hands its goals to the tracker. Win: the "CAPER COMPLETE" stats screen (`win.jpg`, right), wired to `Game.phase`.
AC: no cyan; briefing goals match tracker text word for word; win screen shows per-player awards.

**Delete:** the `Phase`, `Players` and `Fps` labels in `hud.gd` and `hud.tscn` (FPS moves behind a setting), the old `Powers` line (`controls_layer.gd:_hide_old_power_line` then goes too), `_hold_bar` ProgressBar and bracket key text in `prompt_hud.gd`, the corner briefing panel and its tip text in `story_briefing.gd`, the panel code in `story_captions.gd` and `tutorial_hud.gd` (both call the shared caption box), the `n/18` label, every per-file font size override, the level list rows in `menu.gd`, own-player nameplate, PR #21's teal win/lose screens.

## 4. Onboarding

**First 3 minutes**
| Time | Beat | What the player sees and does |
|---|---|---|
| 0:00 | Logo | Animated logo, "press any key" |
| 0:05 | Title | Play is focused. First launch: Play goes straight to "Name your hero" (one field, four colour swatches), then a choice: **Orientation (5 min, solo or crew)** highlighted, or **Skip to the heist** |
| 0:20 | Cold open | 15 s, 3 comic panels, skippable: the Collector took every hero's powers; you are sneaking into his henchman training day to steal samples back |
| 0:35 | Control | Hero drops from a vent into a lit car park. Objective: "Reach the STAFF door". Gold waypoint on the door, 30 m away, door visibly lit |
| 0:40 | Move | Hint chip "WASD MOVE". Clears after 5 m |
| 0:55 | Jump | A barrier across the only path. Chip "SPACE JUMP" appears 2 m before it |
| 1:10 | Sprint | A long ramp with a shutter slowly closing at the far end, in view from the start. Chip "HOLD SHIFT SPRINT". Speed lines, sprint clip and footstep change make it obvious. Missing it just reopens the shutter |
| 1:30 | Interact | Staff door needs a hold-E on a badge reader: first hold ring |
| 1:50 | Sneak | One guard, one crate. Chip "CTRL CROUCH". Being seen = sent back 10 m |
| 2:20 | First power | Sample dispenser on a spotlit plinth: "E TAKE SHRINK", then a vent: "LMB SHRINK". Objective updates on the walkie with its chirp |
| 3:00 | First real goal | Walkie: "Grab the boss's MUG" with waypoint; the player now knows how to read objective, waypoint, prompt and slot |

**Level 00 redesign: "Orientation Day" in 8 steps (from 18).** Each step: one goal line, one waypoint, one hint chip, a physical gate that only the taught action opens. Each player must do steps 1 to 5 themselves (per-player flags; today "any hero" completes for all).
| # | Goal line | Gate | Done when |
|---|---|---|---|
| 1 | Reach the STAFF door | open path | this player moved 5 m |
| 2 | Hop the barrier | 1 m barrier | this player is past it |
| 3 | Beat the shutter | closing shutter on a 20 m lane (opens by itself, no button) | this player crossed while sprinting |
| 4 | Badge in | hold-E reader | hold completed |
| 5 | Slip past Trevor | one guard, crouch cover | this player reached the lab |
| 6 | Take a sample, use the vent | dispenser + vent | vent button pressed |
| 7 | High-five for a fusion | buzzer 10 m up | buzzer hit (BUDDY when solo) |
| 8 | Grab the MUG, get out | 40 s collapse, planted exit shown on the way in | carrier in the car park |
**Cut from the tutorial** (teach in level 01 with a hint chip the first time each becomes useful): ping, quick chat (the intercom step), split-info levers, Stretch, Doodle, Swap, Grow, Phase, the optional cone as a numbered step (keep the cone, the tracker shows it as optional), the pie, the step counter. Brenda stays as colour over the PA, but she never carries the instruction: instructions are chips and goal lines in plain words. Fix A15 by deletion. Use one lit path and warm light at each next gate; no dark checkerboard rooms.

**Level 01 objectives** (waypoint targets are marker groups from `game/levels/level_01/README.md`; pick the nearest matching node, filter by metadata).
| Phase | Primary line | Waypoint target | Optional lines |
|---|---|---|---|
| RIDE_IN 1 | Plant your getaway | nearest `escape_plant` (meta `escape`) | Check the news box |
| RIDE_IN 2 | Find a way inside | nearest `connection` with `type` door/vent/window leading indoors (front door, `dock_shutter`, `skylight` gates) | |
| CAPER 1 | Take back a power | nearest `canister` not yet taken (meta `power`) | Take back all six (n/6) |
| CAPER 2 | Open the vault | the `lever` / `keypad` / `card_reader` whose `target` is `vault_door`; if a `keycard` is needed and unheld, the `keycard` | Open case 14 (`gate` `gallery_cases`); Discover a fusion (`fusion_spot`) |
| CAPER 3 | Steal the Centerpiece | `prize` | Free your crew (`holding_cell`, only when someone is inside) |
| GETAWAY | Get out before the lair comes down | `exit_zone` matching `Game.planted_escape`; else the `exit_zone` with `needs_plant = false` (long way) | |
Rules: the prize carrier's teammates get the waypoint on the carrier; a knocked-out teammate overrides the primary waypoint with a revive marker; `room_zone` `display_name` shows as a 2 s location stamp on first entry.

## 5. Movement feel targets

"Smooth" here means: the feet match the ground, the body anticipates and settles, and the camera never jerks. Tune `feel/movement_tuning.tres`, `crew_visual.gd`, `player_camera.gd`.
| Item | Now (code) | Target |
|---|---|---|
| Jog / sprint / crouch speed | 6.0 / 9.0 / 3.0 m/s | 5.0 / 8.0 / 2.5 m/s |
| Time to jog speed | about 0.09 s (`ground_accel 70`) | 0.18 to 0.22 s (accel 24 to 28) |
| Jog to sprint | instant | 0.30 s |
| Stop from jog | about 0.08 s (`ground_decel 80`) | 0.16 to 0.20 s (decel 26 to 30), with a stop clip above 6 m/s |
| Reverse direction | `turn_accel_mult 1.5` | 0.25 s pivot with a plant-and-turn clip |
| Body turn rate | 14 rad/s | 10 rad/s moving; idle turns over 60 degrees use a turn-in-place clip (0.25 s) |
| Lean | 0.18 rad per unit, max 0.28 | keep max 0.2 rad, smoothed over 0.15 s, plus 6 degrees forward pitch when sprinting |
| Locomotion clips | idle, run, jump | idle, walk, jog, sprint, crouch idle, crouch walk, jump start, fall, land (soft and hard), stop, turn L/R, slide, mantle, carry jog |
| Blending | `play(clip, 0.08 to 0.10)` | `AnimationTree` with a 1D blend space on speed (walk 2, jog 5, sprint 8); state crossfades 0.18 to 0.25 s; jump start 0.08 s; land 0.12 s |
| Foot sliding | not handled | playback rate = speed / clip's authored speed, clamped 0.8 to 1.25; under 2 cm slide per step at any speed |
| Camera follow | 18 /s horizontal, 11 /s vertical | 12 /s horizontal, 8 /s vertical; yaw has no lag |
| FOV | 72, +7 sprint at rate 6 | 70, +8 sprint, in over 0.35 s, out over 0.5 s |
| Camera distance | fixed arm | +0.4 m while sprinting, eased 0.4 s |
| Sprint feedback | FOV only | sprint clip, faster footsteps, dust puffs (`dust_fx.gd`), faint speed lines at screen edge, cape/hair response |
| Remote players | `net_interpolator.gd` | same blend tree driven by interpolated velocity; no pops over 10 cm at 100 ms ping |
AC (from a side-on capture at 60 fps): no visible foot slide at 2, 5 and 8 m/s; a tap of W moves at least one full step with a start and a stop; sprint is identifiable with the HUD hidden; a 180 degree flick shows a pivot, not a snap.

## 6. Immersion beyond the HUD (ordered by impact per effort)

1. **Sprint and footstep feedback** (clip, footsteps by surface, dust): fixes the "Shift does nothing" report directly. Small.
2. **World alarm state**: museum lights shift to red, bells, shutters, music layer steps up. Medium, biggest mood gain.
3. **Auntie Static on the walkie**: every objective change gets a short radio line with squelch. Small once 3.1 exists.
4. **Arrival beat** (experience flow section 0): van pulls up, heroes hop out, camera settles behind you. Medium.
5. **Lit paths**: warm light and a banner at every intended entrance; goals are always the brightest thing in frame (`v2/street_walk.jpg` has no focal point; `v2/atrium.jpg` does). Small per room.
6. **Guards who talk in balloons**: barks over heads, "!" and "?" stings. Small.
7. **Adaptive music**: sneak, caper, alarm, collapse layers in `audio_music.gd`. Medium.
8. **Prize weight**: carry animation, slower turn, teammates' "pass it!" bark, gold sparkle trail. Medium.
9. **Collapse spectacle**: dust falls, chandeliers swing and cracks appear 2 s before each `collapse_zone` drops. Medium.
10. **Comic bookends**: cold-open panels and a results page drawn as a newspaper front page (`screen_compare/newspaper.jpg`). Medium.

## 7. Implementation order: three parallel workstreams

Shared contract, agreed before anyone starts (stream B writes it first, as a stub with signals only): autoload-free node `Objectives` at `game/objectives/objectives.gd` with `set_primary(text, target: Node3D)`, `set_optional(id, text, done)`, `hint(action: StringName, words: String)`, signals `changed` and `hint_changed`. Stream A reads it, stream B writes it. `game/main.gd` and `project.godot` stay with the main thread: each stream asks for its one-line hooks.
| Stream | Owns (nobody else edits) | Order of work |
|---|---|---|
| **A. UI / HUD** | `game/ui/hud.gd`, `game/ui/hud.tscn`, new `game/ui/hud/**`, `game/ui_theme/**`, `game/input/prompt_hud.gd`, `ping_chat.gd`, `pause_menu.gd`, `rebind_menu.gd`, `game/ui/settings_menu.gd` | 1 theme (fonts, comic box, shaders, icons, type variations); 2 tracker + waypoints; 3 prompt and hold ring; 4 slots; 5 caption box; 6 alarm, timer, crew strip; 7 pings and chat wheel; 8 pause; 9 knockout feedback. Each step ends with a 1080p screenshot checked against its AC |
| **B. Onboarding / objectives** | new `game/objectives/**`, `game/levels/level_00/**`, `game/levels/level_01/story/**`, `game/ui/menu.gd` (first-launch flow only) | 1 `Objectives` stub; 2 level 01 objective table wired to phases and groups; 3 level 00 cut to 8 steps with per-player gating; 4 first-launch routing and cold open; 5 captions and briefing call stream A's caption box; 6 first-use hint chips in level 01 for the cut tutorial topics |
| **C. Movement / animation** | `game/player/crew_visual.gd`, `game/player/player_camera.gd`, `game/feel/**`, movement code in `game/player/player.gd`, hero animation assets | 1 tuning numbers and camera; 2 AnimationTree blend space with rate matching; 3 sprint, stop, turn, land clips; 4 sprint feedback (dust, footsteps, speed lines hook handed to A as a signal); 5 remote-player check at 100 ms |
Merge order: A1 and B1 first (same day), then all three in parallel; C has no dependency on A or B. Done means: a new player, told nothing, reaches the first objective of level 00 in under 60 s and finishes it in under 6 min, and every AC above passes on a screenshot.
