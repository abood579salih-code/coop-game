# Level 01 "Opening Night": moments, music and light

Written 2026-12-16. This is the director's shot list for Level 1: what the run should feel like minute by minute, what plays, what the lights do, and who builds each piece. It sits on top of `LEVEL_01_EXPERIENCE_FLOW.md` (the beat times), `VISION.md` (the palette rule and the "quiet, then a burst" vault), `DIRECTOR_PLAN.md` (the 100 FPS budget) and `docs/UX_DIRECTION.md` (one caption, one prompt, gold means "do this", red means danger only). Level 1 is the baseline: once you like it, every later level copies its shape.

Three facts shape everything below:
- **The escape clock is 48 seconds**, not 90. Every getaway time in this doc is counted in seconds after the lift ("T+").
- **Most of the music already exists and is simply not plugged in.** Seven finished cues and four layers are sitting unused. Wiring them is the cheapest big win in this doc.
- **Decided already, not reopened here:** camera 3.2 m behind the hero, thin ink outline, strict sprint lesson.

Plain-word glossary for this doc:
- **Cue**: one piece of music. **Stem**: one layer of a cue (for example only the bass) that can be faded in and out on its own.
- **Sting / stinger**: a 5 to 7 second musical "ta-da" that plays once.
- **Duck**: turn the music down briefly so a voice or sound is heard.
- **Low-pass filter**: makes sound muffled, like hearing it through a wall.
- **Exposure**: overall picture brightness. **Ambient**: the faint fill light in shadows. **Fog**: haze that light beams show up in.
- **FOV**: how wide the camera sees. Narrow feels close and tense, wide feels fast.
- **Hit-stop**: the picture holds still for a tenth of a second on a big impact.
- **Host**: the player whose computer runs the match.

---

## A. The three moments players will retell

### A1. "The van door" (arrival, 0:00 to 0:08)

Today the crew simply appears on the street. This is the first thing a new friend sees, so it must say "you are in a comic, and you are the stars".

| Second | What happens |
|---|---|
| 0.0 | Black screen. City hum, rain tick on a van roof. Title card slams in: **RUN 1: OPENING NIGHT** with the sub-line "He kept the ticket. You kept the stub." (text already written). |
| 1.0 | Cut to a low camera on wet street, looking east. Headlights sweep in from the left. The laundry van brakes with a squeak. Briefing music is playing quietly. |
| 2.5 | Side door slides open (one heavy "ka-chunk"). Warm yellow light spills from inside the van onto the road. |
| 3.0 to 5.0 | Each hero hops out, half a second apart, in crew colour. Each landing gets a small name tag (player name, crew colour) and a footstep splash. |
| 5.0 | Camera lifts and swings right, past the banner "OPENING NIGHT: THE COLLECTOR'S COLLECTION", so the whole museum front fills the frame: cold blue stone, warm windows. Hero sting plays (the "ta-da"). |
| 6.5 to 8.0 | Camera glides down behind your own hero and becomes the normal play camera at 3.2 m. Benchley's tip arrives as a phone text. Stealth music base layer fades in. |

- **Camera:** always third person, three shots joined as one move (low street, swing past the banner, settle behind the hero). FOV 50 on the low shot widening to the normal play value. Any key skips for that player only; the others keep watching.
- **Light:** the street is the warm place (VISION rule). Van interior WARM (1, 0.76, 0.48); street lamps the same family; the museum stone lit by the cold moon. Exposure stays at the street value 1.25.
- **Music:** `ost_briefing` under the title card, `ost_stinger_hero` on the swing, then the stealth base layer.
- **Sound:** van brake squeak, door ka-chunk, four different landing splashes, distant gala string quartet from the building.
- **UI card:** the title card above, then the four name tags. Nothing else on screen until the camera lands.
- **Why it lands:** friends see their own names and colours introduced like a cast. It takes 8 seconds and teaches where the museum is and where the van (their way home) is.
- **Exists:** title card text, briefing lines, the tip, hero models, the street, both music files.
- **Must be built:** the camera move with skip, the van arriving and its door, name tags, phone-text style for the tip, van door and brake sounds. The gate and Valet Vince are separate work (see E, item M9).
- **Cost:** none while playing. During the move one extra camera is active and the HUD is hidden, so it is cheaper than normal play.

### A2. "The hush and the grab" (vault opens at 9:30, lift at 10:15)

VISION says: quiet, then a burst. Today the vault door has no sound of its own, there is no slow moment, and the big card only appears at the grab. Split it into two halves so the quiet has room.

**Half one: the door (about 6 seconds, players keep full control)**

| Second | What happens |
|---|---|
| 0.0 | Correct code entered. Keypad turns gold. All music layers drop out except a soft low hum. |
| 0.3 | Three heavy bolt clunks, one after another, each with a tiny camera bump. |
| 1.5 | Door rolls aside with a long steel groan. A blade of gold light opens across the dark floor and over the heroes. |
| 2.5 | The snow globe is visible on its pedestal, snow swirling, lit from above. Vault hum fades up. A slowed, bell-like version of the theme plays once (the Collector sting is the stand-in until that exists). |
| 4.0 | Intercom: "Who opened my vault? Only I open my vault. Ceremonially. With a small trumpet." (already written) |
| 6.0 | Stealth base layer creeps back, very quiet. |

**Half two: the lift (about 3 seconds)**

| Second | What happens |
|---|---|
| 0.0 | Two heroes finish the 1 second hold. Hit-stop: the picture holds for about 0.12 s. Sound goes muffled. |
| 0.12 | White flash. Card slams in: **THE SNOW GLOBE!** "A tiny model of the city. Why does he have this?" (already built, shake 0.6, flash 0.8) |
| 0.5 | Silence for half a second except the globe's music-box tinkle. This gap is the joke and the breath. |
| 1.0 | Siren. Every light in the building snaps red. Shutters slam. `ost_collapse` starts at full speed. The wristwatch timer drops in showing 48. |
| 1.5 | Intercom: "MY SNOW GLOBE. Fine. FINE. Building, you may have your tantrum." then Auntie Static: "You've got it! Now run." (already written) |
| 2.6 | Card leaves. First floor section falls behind the crew with a rumble and a shake (already built, shake 0.65). |

- **Camera:** on the door, a gentle push in (FOV narrows by 6 degrees over 2 s, then returns) for anyone standing within 10 m of the door. On the lift, a short pull back and up so both carriers and the globe are in frame, then snap back.
- **About slow motion:** true slow motion would slow the whole match for four people on four computers and can cause stutter. The plan uses a **look-alike**: the hit-stop, muffled sound, camera move and flash happen on each screen while the match keeps running. It reads as slow motion and is safe online.
- **Light:** vault exposure is 1.0, the darkest room, so the gold light reads as treasure. On the door: one GOLD (1, 0.80, 0.42) spot through the doorway with a visible beam in the haze. On the lift: the alarm look (section D) arrives in 0.3 s instead of a slow fade.
- **Why it lands:** the only silent ten seconds in the run sit directly before the loudest ten. Friends will be whispering on voice chat, then shouting.
- **Exists:** the card, shake, flash, both intercom lines, siren, red alarm look, shutters, collapse falls, `vault_hum` ambience file, `ost_collapse` file.
- **Must be built:** door sounds and bolt clunks (the vault sound slot in `moments.json` is empty), music drop-out and return, door light beam, FOV push, hit-stop look-alike, muffle on lift, snap-to-red on lift, the watch showing 48.
- **Cost:** the door beam is one shadowed spotlight, about 0.2 ms, inside the existing shadow budget if one other vault light gives up its shadow. Everything else is free.

### A3. "You planted this" (the last ten seconds, about T+38 to T+48)

The promise of the level is "what you do on the way in decides how you get out". Today the card that says so only appears after the run is over. Move it to the moment the crew sees their ride.

| Second (after lift) | What happens |
|---|---|
| about T+30 | Crew bursts out of the building toward the planted exit. The red interior is behind them; ahead is warm street light. |
| first sight of the ride | Card: **YOU PLANTED THIS!** (already built, 2.8 s). The ice-cream truck's jingle (or the zipline's cable whine) starts and is heard over the collapse music. |
| T+38 | Last 10 seconds. Countdown ticks (already built). Collapse music has been rising in pitch all along; now the sirens join. |
| arrival at the pad | Carrier crosses the exit pad with the globe. Hit-stop. All sound cuts for a quarter second. |
| +0.25 s | Camera leaves the hero and pulls back and up over the street: the truck (or zipline) leaving, museum roof coming down in dust behind it. Victory music. |
| +3 s | If everyone made it: hero sting on top and the card **CLEAN GETAWAY!** If someone is in the cells: the last image is that hero waving from the steps, card **{name} STAYED FOR THE TOUR.** |
| +6 s | Hard cut to the newspaper front page. Credits cue plays under the results. |

- **Camera:** shake 0.5 during the getaway is already there. New: the pull-back shot on win (one fixed camera position per exit, three in total).
- **Light:** this is the palette rule paying off. Inside is alarm red; the street is the same warm amber it was at 0:00. Running toward warm light *is* running toward safety. No new lights needed outside, only make sure the alarm red does not leak onto the street.
- **Why it lands:** it names the players' own earlier choice at the exact second it saves them, with the silliest sound in the game on top.
- **Exists:** the card, countdown ticks, siren loop, collapse rumbles, victory one-shot, the three escapes, statue ramp and plush wave story beats.
- **Must be built:** fire the card on first sight of the ride instead of at the summary, truck jingle as a positioned sound, win pull-back camera, the two end cards, wave pose for a left-behind hero.
- **Cost:** none in play. The pull-back shot shows the whole street for 3 seconds; test it once at the frame-rate gate.

**A fourth, already working:** the high-five card (SLAP!, hold 1.7) and THE WOBBLE! (2.2) are built and good. They only need the sounds listed in section E.

---

## B. Beat by beat

Times are from the flow doc for a first run. Lighting values are targets for the MUSEUM LOOK thread to tune by eye.

| Beat and time | Target feeling | Camera moment | Music and ambience | Lighting | Sound details | Line on screen |
|---|---|---|---|---|---|---|
| **Arrival** 0:00 to 0:20 | "We're the stars, and we're up to something" | The A1 move, 6 to 8 s, skippable | `ost_briefing`, then hero sting, then stealth **base** layer. City ambience full | Warm street lamps, van glow, cold museum face. Exposure 1.25 | Van door ka-chunk; four landing splashes | Benchley (text): "Henchman Gus hides his doodle pen in the news box. Don't tell him I told you." |
| **Outer security** 0:20 to 3:00 | Playful sneaking, low stakes, first laughs | Soft 1 s nudge toward the gate the first time it is seen | Base layer; **near** layer fades in close to Valet Vince or Dale. Gala quartet leaks from the building | Warm pools with dark gaps between lamps: the gaps are the safe path | Vince's phone taps and little chuckles; truck jingle during the push | Narrator: "[The ice-cream truck plays its jingle. All of it. At full volume.]" Dale: "Not my department." |
| **Lobby** 2:45 to 4:00 | Holding your breath in a suit that does not fit | Sprint FOV kick off while in the Big Guy; slight low angle on Dale | Base + near. City ambience swaps to museum room tone with a 1.5 s crossfade at the door. On a wobble: tuba sting and 3 s music sag (built) | First step into the cold: exposure 1.25 to 1.12 over 1.5 s, STEEL (0.66, 0.78, 1) moonlight through the doors, one WARM desk lamp on Darlene | Footsteps change from wet street to echoing marble; turnstile ratchet | Collector (intercom): "This is a recorded message. Welcome to my museum. Touch nothing. Admire everything." |
| **Gallery** 4:00 to 5:30 | Kids in a sweet shop | 1 s nudge to the cases when the reader goes green (flow doc `[cam]`) | Base + near by Gary's distance | Cold room, CASE_GLOW (0.7, 0.92, 1) on the powers so they are the brightest things | Case latch pop and a tiny party-horn; Gary's keys jingle as his position tell | Collector: "Motion in the gallery. Probably the cleaner. We don't have a cleaner." |
| **Atrium** 5:30 to 7:00 | Awe, then mischief | First entry: camera tilts up the statue for 1.5 s, then returns | Base; near with Shelly. The hall is big, so add long echo here only. Fusion card on a high-five | The grandest cold room: moon shaft from the skylight onto the statue, GOLD glint on the crown | Footstep echo twice as long; statue creak when the crown is taken | TV gala line: "Please stop touching the ice sculpture of me. It's a limited edition." |
| **Security office** 7:00 to 8:00 | Nosy, clever | None | Base + near (Mo). Monitor hum | Dim room lit by screens, STEEL | Chair squeak; crisp snack crunch as Mo's "busy" tell | Mo beat lines (existing donut beat) |
| **Laser hall** 8:00 to 9:30 | Tightrope concentration | FOV narrows 4 degrees while inside the hall so beams feel closer | Base only, quieter by 3 dB, **suspicion** layer on a near miss. Laser hum that gets louder within 1 m of a beam | Darkest corridor after the vault, RED (1, 0.14, 0.10) beams in visible haze, nothing else red in the building yet | Beam hum pitch-bends on a near miss; keypad beeps rise in pitch per digit | Wrong code: keypad buzz and "1 of 2" (HUD) |
| **Mezzanine** (passing, before and during getaway) | Exposed, seen from below | None | Near layer with Mezz Morris; atrium echo | Cold; rail lights as a guide line toward the vault side | Metal walkway footsteps; Morris humming the theme badly | Mime tip if one is nearby (existing) |
| **Vault** 9:30 to 10:15 | Hush, treasure | A2 half one: gentle push in | Music drops to hum, slow sting, base returns quietly. `vault_hum` ambience | Exposure 1.12 to 1.0, one GOLD beam through the door, globe lit from above | Three bolt clunks; long steel groan | Collector: "Who opened my vault? Only I open my vault. Ceremonially. With a small trumpet." |
| **Lift the Centerpiece** 10:15 | The peak: shock, then panic and laughing | A2 half two: hit-stop, pull back, shake 0.6 | Half second of near silence, then siren and `ost_collapse` | Snap to alarm look in 0.3 s (section D) | Music-box tinkle in the silence; shutters slamming in sequence, far to near | Collector: "MY SNOW GLOBE. Fine. FINE. Building, you may have your tantrum." Static: "You've got it! Now run." |
| **Getaway and collapse** T+0 to T+48 | Sprinting through a tantrum | Shake per falling section (0.65, built), getaway shake 0.5, sprint FOV kick | `ost_collapse` rising, ticks in the last 10 s, siren. Jingle when the ride is seen | Alarm red inside, beacons spinning, dust in beams; warm street outside | Each fall has a crack 0.4 s before the rumble as a warning; globe sloshes when the carriers bump | Statue ramp and plush wave beats (existing). Card: YOU PLANTED THIS! |
| **Win** | Triumph, then "look what we did" | Pull-back over the street, 3 s | Sudden quarter-second silence, `ost_victory`, hero sting if all four are out, then `ost_credits` under the newspaper | Warm street, collapsing red glow behind | Truck jingle fading down the street; one last roof crash | Static: "You did it! Mostly! The snow globe's on the folding table. It hums. I hate it." |
| **Lose** | "So close. Again!" | Section F | Section F | Section F | Section F | Static: "So that went loud. Loud's fine. Loud is just quiet with enthusiasm." |

Timing note for the main thread: the listed escapes are zipline 35 s, getaway car 40 s and long way 70 s, against a 48 s clock. If 70 s is a pre-scaling number, fine; if it is real, the long way cannot be finished and needs a decision.

---

## C. Music wiring plan

**The idea in one line:** the music should climb a ladder with the players' trouble, so there is always somewhere louder to go.

Today the ladder has two rungs (stealth, chase) and the chase track starts the moment anyone is suspicious, so the lift at 10:15 has nothing bigger to play. The fix is four more rungs, all from files that already exist.

| Rung | When | What plays | File | Change from today |
|---|---|---|---|---|
| 0 | Briefing and the arrival camera | Briefing loop (19.2 s) | `ost_briefing` | New wiring |
| 0.5 | Camera swings to the museum | Hero sting (6.2 s, once) | `ost_stinger_hero` | New wiring |
| 1 | Calm, nobody near | Base layer only | `ost_stealth_museum__base` | Replaces the full mix |
| 2 | A guard within about 12 m of any hero | Base + near | `..__near` | Replaces part of the muffle filter's job |
| 3 | Any guard showing "?", a laser near miss, or **alarm 1** | + suspicion layer | `..__suspicion` | Alarm 1 no longer starts the chase track |
| 4 | A guard is actively chasing someone | + spotted layer | `..__spotted` | New |
| 5 | **Alarm 2, lockdown** | Collector sting (6.0 s, once), then chase loop | `ost_stinger_collector`, `ost_chase` | Chase moves from alarm 1 to alarm 2 |
| 6 | **Centerpiece lifted** | Collapse loop (11.4 s, fast, rising) | `ost_collapse` | New wiring, the top rung |
| 7a | Win | Victory, hero sting if all four escaped, then credits loop (85.7 s) under the newspaper | `ost_victory`, `ost_stinger_hero`, `ost_credits` | Credits new |
| 7b | Lose | Busted, Collector sting under the BUSTED card | `ost_busted`, `ost_stinger_collector` | Sting new |

Rules for the build:
1. **Start all four stems together and never stop them**; only their volume changes. They were made the same length and line up exactly, so layers can never drift out of time. Fade time 0.5 s up, 2.0 s down (danger arrives fast and leaves slowly).
2. **Set each layer's volume by ear, not equal.** The soundtrack notes say the base stem is 5 to 6 dB quieter than near and suspicion. Start with base 0 dB, near -4, suspicion -4, spotted -3.
3. **Keep the existing muffle filter** (5 to 20 kHz by guard tension), but narrow it to 8 to 20 kHz so the base layer is not mud when calm.
4. **Duck music 6 dB under every intercom and Auntie Static line**, releasing at the existing 6 dB per second.
5. **Vault door:** fade all layers to silence in 0.4 s, hold about 5 s, bring base back at -6 dB.
6. **Collapse pitch:** leave `ost_collapse` alone for the first 38 s, then raise its speed by 3% for the last 10 s with the ticks. Small, but players feel it.
7. **The Wobble** sag (3 s) stays exactly as built and applies to whichever layers are playing.

Cues that should **not** play in Level 1, and why:
- `ost_stealth_clock` and its four stems belong to Madame Minute's clock lair (Level 2). Using them here would spend her tune early. Wire them with the same ladder code when Level 2 is polished; nothing extra to build.
- `ost_stinger_minute` and `ost_stinger_leviathan` are those two villains' entrances. Reserved.

**Cost:** four music layers playing at once instead of one. This is sound work on the processor, not the graphics card: well under 0.1 ms and a few megabytes of memory. No effect on frame rate.

---

## D. Lighting arc

**The rule (from VISION):** the street is warm, the lair is cold and grand, and only the four crew colours are fully saturated. Level 1 turns that rule into a story: **warm, cold, colder, gold, red, warm again.**

| Stage | Where | Look | Numbers |
|---|---|---|---|
| 1. Warm | Street, arrival, outer security | Amber lamps, wet reflections, cosy van | Exposure 1.25. Lamps WARM (1, 0.76, 0.48). Moon stays as built (energy 0.95) |
| 2. Cold | Lobby, gallery, security | Moonlit marble, small warm desk lamps as "people live here" accents | Exposure 1.12. Ambient as built (0.17, 0.23, 0.40). Fill STEEL (0.66, 0.78, 1). At most one warm lamp per room |
| 3. Cold and grand | Atrium, mezzanine | One big moon shaft on the statue, deep shadows either side | Same exposure. Raise the beam haze here only (from 0.004 toward 0.012) so the shaft shows |
| 4. Colder, with danger | Laser hall | Near dark, red beams are the only colour | Local exposure feel about 1.05 by dimming lights, not the camera. Beams RED (1, 0.14, 0.10). First red the player has seen |
| 5. Gold | Vault | Darkest room, one treasure beam | Exposure 1.0. Door beam GOLD (1, 0.80, 0.42). Globe CASE_GLOW (0.7, 0.92, 1) from above |
| 6. Red | Whole interior after the lift | The alarm look | See below |
| 7. Warm again | Street on the way out | Same as stage 1, untouched | Exposure 1.25, no red outside |

**The alarm look, by stage:**

| Alarm | What the player sees | Values |
|---|---|---|
| 0 calm | As above | As built |
| 1 suspicious | A hint, not a disaster: beacons flick on and turn slowly, the room is 30% of the way to red | Ambient 30% toward (0.55, 0.08, 0.10) over 1.5 s. Saturation +0.04. Fog unchanged |
| 2 lockdown | Full red, shutters, monitors showing the code glow as the only cool-coloured things in the building, so eyes go to them | Ambient fully (0.55, 0.08, 0.10) over 0.8 s, fog red, saturation +0.12, contrast up (all as built) |
| Lift / collapse | Same as lockdown but **arrives in 0.3 s** and pulses | Add: exposure 1.12 down to 1.0 inside so beacons and crew colours pop (exposure does not change with the alarm today). Beacons at 1 pulse per second, matching the UX rule that only an active danger loops |

Guard rails:
- **Crew must stay readable in red.** Red ambient makes the red hero vanish. Keep the existing rim light and thin outline at full strength in alarm, and check the red and gold heroes specifically.
- **Gold stays honest.** During collapse the planted exit route is lit GOLD (gold means "go here" in UX_DIRECTION). The flow doc says teal; UX_DIRECTION bans teal and cyan, so gold wins.
- **No red before the laser hall.** It is saved so it means something.
- **Cost:** all of the above is changing colours and brightness of lights that already exist, which is free. The only additions are the vault door beam (about 0.2 ms, see A2) and more haze in the atrium (stays inside the fog budget in DIRECTOR_PLAN 2.6; if the frame-rate gate fails, lower the haze before anything else).

---

## E. Who builds what

Three owners, no shared files. The rule that keeps it clean:
- **MAIN BUILD** (code) owns `game/audio/`, `game/moments/`, `game/player/`, `game/ui/`, `game/world/`, `game/core/`, `game/levels/level_01/` runtime scripts and story data, and a new folder `game/cinematics/`.
- **MUSEUM LOOK** (art, light, environment) owns `game/render/`, `game/vfx/`, the Level 1 build tools in `game/levels/level_01/tools/`, and a new data file `game/render/light_moods_level_01.json`.
- **GPT** (assets and clips) writes task results only into new files under `game/assets/` and `gpt-tasks/`. GPT never edits code.
- **The one handshake:** MUSEUM LOOK provides named light moods ("street", "museum", "vault", "alarm_1", "alarm_2", "collapse") in its data file and one function to switch mood with a fade time. MAIN BUILD only calls that function. Neither edits the other's files.

Effort: S = under half a day, M = about a day, L = several days. Do them in the order listed.

### MAIN BUILD thread (code)

| # | Task | Effort | Why this order |
|---|---|---|---|
| M1 | Music ladder: play the four museum stems together, volumes driven by guard distance, "?", chasing and alarm level. Move chase to alarm 2 | M | Biggest change in feel for the least work; files exist |
| M2 | Wire `ost_collapse` at the lift, `ost_briefing` at the briefing, `ost_credits` under results, hero and Collector stings (table in C) | S | Same files as M1, finish in one go |
| M3 | Vault door sequence: fill the empty vault sound slot, bolt clunks, music drop-out and return, FOV push | S | Half of signature moment A2 |
| M4 | Lift sequence: hit-stop look-alike, muffle, half-second silence, then siren; call the "collapse" light mood with a 0.3 s fade | S | Other half of A2 |
| M5 | BUSTED card and fail sequence (section F) | M | The fail path has no card today |
| M6 | Move YOU PLANTED THIS! to first sight of the ride; add CLEAN GETAWAY! and STAYED FOR THE TOUR cards; win pull-back camera | M | Signature moment A3 |
| M7 | Arrival camera in `game/cinematics/`: three shots, per-player skip, name tags, phone-text tip | L | Signature moment A1; needs the van asset (G2) but can be built with a box first |
| M8 | Small sounds: ambience crossfade at the door, intercom ducking, 12 m near-layer distance, laser hum by distance, crack before each floor fall | S | Polish that makes rooms feel different |
| M9 | Gate, Valet Vince and fence camera in level data and guard setup | L | From the flow doc; last because the run is complete without it |

### MUSEUM LOOK thread (art, lighting, environment)

| # | Task | Effort | Notes |
|---|---|---|---|
| L1 | Light moods file and the switch function (the handshake above) | S | Unblocks M4 and M5 |
| L2 | Alarm look split into three strengths, plus interior exposure drop to 1.0 during collapse; check red and gold heroes stay readable | S | Section D table |
| L3 | Vault: darken the room, add the GOLD door beam with haze, globe top light | S | About 0.2 ms; trade one other vault shadow for it |
| L4 | Atrium moon shaft on the statue and stronger haze in that room only | S | Measure at the frame-rate gate |
| L5 | Street warmth pass: lamp pools with dark gaps, van parking spot lit, alarm red kept indoors | M | Sets up both the arrival and the getaway payoff |
| L6 | Laser hall: dim to near dark, beams the only red, visible haze in beams | S | |
| L7 | Gold route lights for the planted exit during collapse (replacing teal) | S | |
| L8 | Dust puff and beam-dust particles on each collapse fall | S | Keep particle counts low; test with four players |

### GPT (assets and clips)

New task files, numbered after the current queue (020 is the latest).

| # | Task | Effort | Delivers to |
|---|---|---|---|
| G1 | Sound pack "vault and lift": three bolt clunks, steel door groan, music-box tinkle for the globe, shutter slam in three sizes, floor crack warning | S | `game/assets/audio/gadgets/` (new files) |
| G2 | Laundry van model with a sliding side door, plus brake squeak and door ka-chunk sounds | M | `game/assets/` models and `audio/movement/` |
| G3 | Hero clips: hop out of van, wave from the steps, cuffed shrug for BUSTED, two-person globe lift | M | Alongside task 019 locomotion clips |
| G4 | Ice-cream truck jingle as a short loop that plays the four-note theme, and a zipline cable whine | S | `game/assets/audio/gadgets/` |
| G5 | Guard tells: Vince phone taps and chuckle, Gary keys, Mo snack crunch, Morris humming the theme off-key | S | `game/assets/audio/guards/` |
| G6 | Slow bell-and-choir version of the theme for the vault door (about 6 s). Until it arrives the Collector sting stands in | S | `game/assets/audio/music/ost/` |
| G7 | Opening-night banner art and a BUSTED rubber-stamp graphic in the comic style | S | `game/assets/` textures |

---

## F. Failing should be as good as winning

VISION says the fail must be as satisfying as the success, and a wipe is never a game over. Today losing plays one music hit and shows the debrief, with no card. Build this instead (MAIN task M5).

**Getting caught one at a time (already partly built):**
- A caught hero gets the Collector on a screen: "Ah! A hero. Loose. Unboxed. Do you know what that does to your value?" The rest of the crew gets Auntie Static: "He's monologuing at your friend. Good. Let him. Go open that cell."
- Add: the stealth music does not stop. The spotted layer drops away and a comedy tuba line (the Wobble instrument) takes over for that player only, so being in a cell sounds funny rather than punishing.
- Add: the "2 in cells" counter pulses gold, not red, because it is something to *do*.

**The whole crew is caught, or the clock runs out (about 7 seconds):**

| Second | What happens |
|---|---|
| 0.0 | Hit-stop. Music cuts dead mid-bar. One long beat of silence, only the snow globe tinkling as it rolls to a stop. |
| 0.6 | A giant rubber stamp slams down: **BUSTED!** in red with a stamp thud and 4-pixel shake. Sub-line built from the run, for example "So close. 6 seconds short." or "Caught in the gift shop. Again." |
| 1.5 | `ost_busted` plays. Camera pulls back to show the crew sitting in a row in the cells, each doing the cuffed shrug. If time ran out instead, the shot is the four heroes sticking out of a pile of rubble and plush toys, dusty but fine. |
| 3.0 | Collector sting. His face on the cell-block monitor: "Don't struggle. You'll crease." |
| 5.0 | Auntie Static: "So that went loud. Loud's fine. Loud is just quiet with enthusiasm." then "He's throwing the gala again tomorrow. Man can't stop toasting himself. Go again." |
| 7.0 | Newspaper with a fail headline, the same awards as a win (every player always gets one), and a big gold **GO AGAIN** button that is the default choice. |

Why this works:
- **It ends on a joke and an invitation**, not on a red "game over".
- **It shows how close they were.** The sub-line always includes one true number from the run (seconds left, metres from the exit, powers recovered). "6 seconds short" is what makes friends press Go Again.
- **Nobody is blamed.** Awards stay funny, never cruel. Nobody dies; the worst fate is a display case.
- **Light:** the alarm red fades to the calm cold look over 2 s when the stamp lands, so the fail feels like the tantrum ending, not like punishment.
- **Cost:** none in play; it is a card, one camera position and existing music.

---

## G. Acceptance test: five things you can check in one playthrough

Play one full run with at least two players, sound on. Each check is a yes or no.

1. **The start has an entrance.** The run opens with a title card and a van arriving, each hero hops out with a name tag, and the camera ends up behind your hero within about 8 seconds. Pressing any key skips it for you.
2. **The music follows your trouble.** Standing alone it is thin and quiet. Near a guard it thickens. When a guard chases, it thickens again. It only becomes the fast chase tune at lockdown, and it changes to a new, faster tune the moment the snow globe is lifted. You should hear at least four clearly different levels of intensity.
3. **The vault goes quiet, then loud.** When the vault door opens the music stops, you hear three clunks and a groan, and gold light falls across the floor. When the globe is lifted there is a short freeze, half a second of near silence, then siren, red lights and the 48 second watch all arrive together.
4. **Warm outside, cold inside, red in alarm, warm again.** The street looks amber at the start; the museum looks blue-grey; nothing is red until the laser hall; after the lift the whole inside is red but your four heroes are still easy to tell apart; and the street you escape into is the same amber as the start.
5. **Both endings are worth seeing.** Win once and lose once. The win shows "YOU PLANTED THIS!" when you first see your ride, then a pull-back shot of the escape. The loss shows a "BUSTED!" stamp with a line saying how close you were, a funny shot of the crew, and a Go Again button already selected.

Throughout the run, the frame-rate counter should stay at 100 or more on the RTX 4060 laptop, including during the collapse with the vault beam and atrium haze on. If it does not, the first things to switch off are the atrium haze increase, then the vault beam's shadow.
