# Level 01 experience flow: "Opening Night"

Moment-to-moment design for a first run, 4 players. Built on `docs/levels/level_01_opening_night.md`, `docs/design/FUN_AND_DIFFICULTY.md` (the planned heavy prize, cells, BUSTED, west long-way exit, getaway posts, run summary) and `docs/DECISIONS.md`. Not covered here: key bindings, networking, audio mixing. Hooks like `[snd]` and `[cam]` name where a cue belongs, nothing more. All times are first guesses for the playtest to replace.

## 0. Arrival: no instant spawn (person's ask, 2026-12-15)

The run must not start with the crew standing in front of the door. It starts with an arrival, always in third person (the camera never goes first person, even inside the Big Guy suit: Legs sees the suit's interior as an over-the-shoulder view).

**Arrival beat (0:00 to 0:20).** The crew's ride (a borrowed laundry van, the Heromobile later) pulls into the far west end of Gala Street at night. A 6 to 8 s skippable camera move in third person: van doors open, each hero hops out in their colour, the camera swings past the museum's banners ("OPENING NIGHT: THE COLLECTOR'S COLLECTION") and settles behind the host. Control starts the moment your hero lands; any key skips. The informant's tip shows as a text message on screen.

**Outer security: get past the gates (0:20 to 3:00).** The museum grounds sit behind a gala-night perimeter, so "outside" is its own small stealth puzzle before the real entry:
| Layer | What it is | Ways past |
|---|---|---|
| Perimeter gate | Wrought-iron gate across the street with a valet booth, open only for vans and VIPs | Big Guy walks through as "staff"; time the caterer's truck and walk beside it; Doodle a ladder over the fence; Stretch over the hedge |
| Valet Vince (new guard, static, phone in hand) | Looks up from his phone every 8 s | Pass while he scrolls; Head's chat line "I'm with the caterers" |
| Camera on the fence | Sweeping cone, 10 s loop | Doodle a cardboard cut-out in front of it (funny); or just time it |
| Doorman Dale | Existing front door guard | As designed (Big Guy, dock, skylight) |

The plant spots (ice-cream truck, zipline) and the news box sit **inside** the gate, so planting is part of getting in, not a free warm-up. Getting spotted at the gate is alarm 1, never a fail: the run starts "loud" instead.

This is level dependent: later levels can arrive by boat, sewer, or parachute. The rule for every level is the same: a short third-person arrival, then an outer layer that teaches the level's tone before the main entry.

**Build notes.** Level data: move `spawn` to the street's west end (cells x 0 to 3) behind a new gate line at about x 8, add `valet` guard and a `fence_camera`. Code: an arrival camera path (skippable), a gate interactable that opens for the Big Guy or a timed NPC truck. Ask the main thread before building: the greybox street layout is theirs.

## 1. Beat map of a typical first run (4 players, about 14 min)

T = tension, R = release, L = laugh. "Decision/threat" means the player must choose or react.

| Time | Beat | Feel | Decision or threat |
|---|---|---|---|
| 0:00 | Drop onto Gala Street. Informant tip on screen. Objective: "Grab the Doodle pen" | R | Walk to news box |
| 0:30 | Canister pop, first Doodle scribble. **First laugh (L1):** the pen draws whatever the player does badly, the squiggle gets a "Gus" signature | R, L | Try Doodle on the pavement |
| 1:00 | Plant choice: truck or zipline. Truck push, jingle plays for 6 s. **L2** | R, L | Pick the plant, argue |
| 2:15 | Choose the entry. Van is the loud, obvious one | T | Team vote |
| 2:45 | Big Guy walk to the door, Dale sweeps, Legs hits the turnstile. **L3** | T, L | Suspicion bar, Head lines |
| 4:00 | Keycard swiped, inside the gallery. Gary is 45 s away | T | Gallery timing |
| 4:45 | Cases open, plaques read. Shrink and Stretch in hand. | R, L | Who takes what |
| 5:30 | Atrium. Shelly's 3 s statue stare. "No launching people" sign | T | Read her loop |
| 6:15 | High-five, Pocket Rocket, launch, Swap from the crown. **Biggest laugh so far (L4)** | R, L | Fusion discovery |
| 7:00 | Walk up to the security office. Monitor Mo, code on screens | T | Read the code, remember it |
| 8:00 | Laser Hall. Shrink crawl, Swap across, momentum into the door. **L5** | T, L | Keypad, 2 wrong codes = alarm |
| 9:30 | Vault: Grow and Phase. Doorway joke. Prize in sight | R, L | Who carries |
| 10:15 | Lift the Centerpiece. Siren, shutter, lasers die | **peak T** | 90 s clock |
| 10:25 to 11:45 | Getaway: vault holes, 25 s gap, stairs or zip | T | Constant |
| 11:45 | Exit, newspaper. Headline from the run. **L6** | R, L | None |

Longest quiet stretch to watch: **0:45 to 2:15 (street planning)** and **6:15 to 7:00 (walk to the security office)**. The first is fine if jokes land (about 90 s of low stakes, over the 60 s target). Fix in section 5.

## 2. Interaction table

Prompt text uses a placeholder `[E]`. Hold times are first guesses. Solo means "works alone".

| Interactable | Signpost | Prompt | Press / hold | Co-op | Success feedback | Failure feedback | Funny version | Fix or add |
|---|---|---|---|---|---|---|---|---|
| News box canister (Doodle) | Informant tip, gold glow, a guard-free box with sticker "GUS" | "Take pen" | Hold 0.8 s | Solo | Canister bursts to confetti, power icon fills slot, tiny doodle puff `[snd]` | Slots full: "Hands full. Drop something" | The pen's first line writes "GUS WAS HERE" | Add HUD objective, glow ring |
| Plant spots (truck, zipline) | Objective line, pulsing marker, truck jingle audible from spawn | "Plant getaway" | Truck: hold push 6 s with 2 players, zipline: 3 s hold | Truck needs 2 | Ride icon appears on HUD, other spot greys out with "Already planted" | Truck alone: "Heavy. Needs two" | Jingle plays the whole push | Show "Your ride: TRUCK" on HUD for the getaway |
| Van and Big Guy suit | Van door open, spare head sticking out, sign on van | "Climb in (1/4)" | Press, fills seats | 2+ | Suit assembles with a wobble, roles shown on screen `[cam]` | Alone: "Need one more pair of legs" | Suit trips on the curb | Role cards per seat, short |
| Keycard on desk | Glints, in line of sight of Darlene's desk | "Swipe card" | Press, Arms role only | 2+ in suit | Card ping `[snd]`, card icon on HUD | Darlene sees: suspicion up, "?" | Card is in her sandwich | Darlene distraction line makes it safe |
| Turnstile | Sign "STAFF ONLY", reader blinks red | "Swipe" | Press with card | Any | Green, gate spins | No card: buzz, bar flashes red | Legs walks into it, suit buckles | Keep the stumble, no penalty |
| Card reader `K` | Blinking light by the cases, same icon as keycard | "Swipe card" | Press | Any | Both cases click open | No card: "Needs staff card" | Cases pop with a party noise | Show card icon on case |
| Display cases | Plaques, glowing power in glass | "Smash (loud)" if no card | Press, smash is instant, alarm +1 | Solo | Alarm tick UI, Gary "!" if he's near | Glass crack, Gary barks | Plaque still readable on the floor | Plaque text always present |
| Levers (case release, dock shutter) | Yellow handle, arrow ping from objective | "Pull" | Press | Solo | Gate moves, 1 s camera nudge toward the gate `[cam]` | Locked behind staff door: "Staff door" | Lever sticks, squeaks | Briefly show what it opened |
| Statue crown (Swap) | Gold glint at the top, sign | "Grab" when in reach | Press | Rocket or 12 m Stretch | Crown pops, Swap icon, statue wobbles | Too far: "Out of reach" | Statue wiggles its eyebrow | Camera tilt up on first look |
| Monitors / code | Screen glow, "?" icon over security desk | "Read code" | Hold in 3 m range, auto | Solo (15 s memory) | Digits on HUD, "Remember this" | Too far: digits blur | Mo's snack covers a digit | Digits visible 8 s, then fade |
| Keypad `k` | Glows white, big "###" | "Enter code" | Press, then type | Co-op (reader + typist) | Vault clunks open `[snd]` | Wrong: red flash, buzz, "1 of 2" | Keypad insults you | Show wrong count |
| Lasers | Red beams in haze, dust motes | Auto | Touch triggers | Solo | None | Alarm +1, zap pose | Hero "bonks" into beam | Distinct near-miss glow at 0.3 m |
| Vault door | Heavy door on the screen, plaque | Opens via keypad | Auto | Co-op | Heavy door slide, whoosh | Locked: "Needs code" | Swap momentum into it | Dent the door on collision |
| Pedestals (Grow, Phase) | Spotlight, gold glow, plaques | "Take" | Hold 0.8 s | Solo | Canister bursts, slot fill | Slots full message | Plaque: "STILL MINE" | Warn on slot overflow |
| Centerpiece lift and carry | Spotlight, velvet ropes, plaque, swirling snow | "Lift (1/2)" | Hold 1 s | **2 needed** unless Grown | Siren starts, wobble, prize bounces | Alone: "TOO HEAVY! Get help" (first time) | Snow storm inside it | Show carrier icons on HUD |
| Cells | Cell block lit, counter "2 in cells" | "Open bars" | Hold 2 s | Rescuer outside | Bars swing, freed hero blinks out `[snd]` | Guard in view: hold cancels | Prisoner waves from the bars | Add HUD cell counter |
| Revive | Downed hero icon pulsing | "Revive" | Hold 2 s | Any | Up with a heal pop | Interrupted: bar resets | Prone hero says one line | Show distance to downed |
| Exits (plant, long way) | HUD icon "Your ride: TRUCK", lit pad | Auto at pad | Needs prize | Carrier inside | Win banner and camera pull-out `[cam]` | No prize: "Take the Centerpiece" | Truck jingle on exit | Show hint 20 s before collapse end |
| Gift shop window | Bright shop sign, window cracked decal | "Smash" | Hold 3 s (instant if Grown) | Solo | Plush shower, window glass flies | Alarm +1, Gary arrives | Plush of The Collector bounce | Keep 3 s tiny |
| Doodled donut | Mo's snack icon, doodle preview | "Draw" | Hold draw | Solo | Mo goes for it, "?" turns happy | Mo ignores if he sees you | Vanishes in his hand | Show outline preview |
| High-five / fusion spots | Floor decal, sign "No launching people" | "High-five (2m)" | Both press within 0.5 s | Needs 2 | Slow-mo clap `[cam]`, fusion icon | "???" and both fall over | Both flop | Only teach with a hint once |

## 3. Small touches (about 26)

| # | Touch | Tag |
|---|---|---|
| 1 | Guard "?" over head while suspicion builds, fades if it drops | [must] |
| 2 | Guard "!" with a 0.6 s beat before chase | [must] |
| 3 | Objective line per act on the HUD | [must] |
| 4 | Collapse timer big and loud, red under 20 s | [must] |
| 5 | Prize carry wobble and slow walk (heavy) | [must] |
| 6 | Camera shake on each collapse event, scaled by size | [must] |
| 7 | Ping on any object, with "?" shown on interactables | [must] |
| 8 | Run summary newspaper headline built from the run | [must] |
| 9 | Plaques at cases, statue, prize in The Collector's voice | [should] |
| 10 | Guard barks per state: calm, suspicious, chase, lost, bored | [should] |
| 11 | Guard idle animations (scratch, sneeze, yawn, check watch) | [should] |
| 12 | Near-miss feedback: screen edge pulse and a "whew" when a cone sweeps past | [should] |
| 13 | Cell counter on HUD and a "BUSTED" card | [should] |
| 14 | Plant state on getaway HUD | [should] |
| 15 | Player idle: bounce, look around after 8 s | [should] |
| 16 | First-time hints that never repeat: "TOO HEAVY", "Hold [E]", "High-five" | [should] |
| 17 | Carrier icons above the Centerpiece | [should] |
| 18 | Doorman Dale sneezes on a timer and says "bless you" if he hears you | [nice] |
| 19 | Mo's confused face after the donut vanishes | [nice] |
| 20 | Ice-cream truck jingle follows the truck | [nice] |
| 21 | Gift shop plush wave at t=80 | [nice] |
| 22 | Statue topple slow-mo, 1 s | [nice] |
| 23 | Revived hero says a one-liner | [nice] |
| 24 | Fusion flop shows "???" sign | [nice] |
| 25 | Newspaper side headlines for medals | [nice] |
| 26 | Loading screen jokes rotating, never twice in a row | [nice] |

## 4. Onboarding without a tutorial wall

One new idea per room. Hints are one line, shown once, then stored per profile.

| Where | Teaches | How |
|---|---|---|
| Street, news box | Interact and hold | Gold glow, "Hold [E]" shown once |
| Street, doodle | Using a power | First use free, one-line hint "Draw a ladder" |
| Plant spots | Choices have a cost | "Plant ONE" objective; second spot greys out |
| Van | Co-op roles | Role cards, 10 s max |
| Lobby | Stealth and the "?" | Dale sweep is slow and obvious |
| Gallery | Timing a patrol | Gary loop long, gap shown by his footsteps |
| Atrium | Fusion | "No launching people" sign, hint after 45 s idle |
| Security office | Split knowledge | Monitor icon, keypad icon matches |
| Laser Hall | Powers solve puzzles | Beam heights readable, Shrink or Swap hint |
| Vault | Heavy prize and clock | "TOO HEAVY" once, siren |

## 5. Flow risks

| Risk | Where | Fix |
|---|---|---|
| Street planning drags past 60 s | Street | Objective countdown "Guards swap in 3 min", Dale starts a visible slow sweep |
| Players split and nobody reads the code | Security office | Auto-ping code display for the second player, TV icon on HUD |
| Lost: where is the vault? | Upper floor | Objective arrow after the second power |
| Stuck: truck needs 2 and one player is away | Street | Prompt shows "Needs 2 near", ping button |
| Stuck: Big Guy falls apart in the lobby | Lobby | Safe fallback: free retry, no penalty, alarm 1 |
| Boredom: Mo's 20 s wait | Security office | Donut doodle hint, 15 s cap, visible timer on Mo's chair |
| Split: someone in a cell, others leave | Lobby cells | "2 in cells" counter, cells next to Big Guy route, rescue ping |
| Wrong turn in getaway | Collapse | Exit arrow in HUD, planted route lit in teal |
| Long way too easy or too hard | Getaway | Use the planned west exit, 1 carrier slow walk |
| Skylight lands on the atrium patrol | Skylight entry | Soft "Shelly looks" cue, 3 s grace |

## 6. Top 12 to build

| # | Build | Owner |
|---|---|---|
| 1 | Heavy prize, 2 carriers, "TOO HEAVY" hint | Main code thread |
| 2 | Holding cells and 2 s rescue hold | Main code thread |
| 3 | BUSTED lose and results screen with headline | Main code + UI thread |
| 4 | Guard "?" and "!" icons, plus barks | UI thread + art/GPT |
| 5 | HUD objective line per act, plant state, cell counter | UI thread |
| 6 | Collapse timer, camera shakes, siren cue hooks | Main code thread |
| 7 | Move long-way exit west, getaway guard posts | Main code + level data |
| 8 | Run summary telemetry and newspaper lines | Main code thread |
| 9 | Plaques and signs (statue, cases, "No launching people") | Art/GPT + level data |
| 10 | Guard idle animations and near-miss pulse | Art/GPT + UI thread |
| 11 | Per-profile first-time hints, never repeat | UI thread |
| 12 | Doodle donut, gift shop window hold, high-five flop | Main code thread |
