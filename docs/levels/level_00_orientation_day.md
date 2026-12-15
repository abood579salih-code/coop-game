# Level 00: Orientation Day

**Villain:** The Collector (absent, as always). **Lair:** the Henchman Orientation Annex, a prefab training hall behind his museum.
**Length:** 7 to 10 minutes. **Players:** 1 to 4. Keyboard and mouse. Cannot be failed.
**Data:** [`level_00_orientation_day.json`](level_00_orientation_day.json) is the source of truth for every room, door, guard, timing and tutorial line below. The maps here are rendered from it.

## The pitch for this level

The Collector trains his new henchmen in a prefab hall with a gym, a craft room and a break-room budget of zero. The training is a tape: **Brenda from Henchman Resources**, cheerful, pre-recorded, played over the PA. The tape teaches henchmen how to spot heroes, so it explains, step by step, exactly what heroes do and which buttons they press.

The heroes walk in on Orientation Day and take the course. The annex also holds free "training samples" of all six powers, so trainees know what they look like. At the end sits the boss's WORLD'S BEST BOSS mug, which is wired to the self-destruct.

The joke carries the teaching: every prompt is Brenda telling henchmen what not to allow, and the player doing it anyway. No pop-up windows, no pausing. A small key hint sits under each subtitle.

It teaches, in order: move, jump, sprint, quick-chat, stealth, ping, split information, picking up powers, all six slice powers, the high-five fusion, the prize and the getaway, plus the game's core rule (what you do on the way in decides how you get out) with one traffic cone.

## Maps

1 character = 2 m. North is up, the car park is south. Ground floor is y = 0 m, the office is y = 6 m. The gym is double height (12 m ceiling).

```
== GROUND FLOOR ==
    000000000011111111112222222222333333
    012345678901234567890123456789012345
 0  ####################################
 1  #......#...LLLLL#.......#......%..a#
 2  #......#........#.1...2.#.3....%.s.#
 3  #......+........+.......#......%...#
 4  #..cc..#........#....^..#.......%%%#
 5  #h.....#M.......#.......#..........#
 6  #..cc..############v##+##.......g4.#
 7  #......#.......!........#..........#
 8  #.g....#.g..............+..........#
 9  #.....h#......B*........############
10  #......#................#......#.SS#
11  ###+####................#.5....#.SS#
12  #......#....c.....c.....#......#.SS#
13  #......#................+......D.SS#
14  #......+................#......#...#
15  #....TT#................#.6....#...#
16  #....TT#................#......#...#
17  ###F########################*####X##
18  ,,,,i,,,,,,,,|,,,,,,,,,,=,,,,,,,,C,,
19  ,,,,,,,,,,,,,|,,,,,,,,b,=,,,,,,,,,,,
20  ,,,,,,,,,,,,,|,,,,,,,,,,=,,,,,@@@@,,
21  ,,,,,,,,,,,,,|,,,,,,,,,,=,,,,,,,,,,,

== UPPER FLOOR (rows 6 to 17) ==
    000000000011111111112222222222333333
    012345678901234567890123456789012345
 6  ####################################
 7  ########~~~~~~~~~~~~~~~~############
 8  ########~~~~~~~~~~~~~~~~############
 9  ########~~~~~~~~~~~~~~~~############
10  ########~~~~~~~~~~~~~~~~#........SS#
11  ########~~~~~~~~~~~~~~~~W........SS#
12  ########~~~~~~~~~~~~~~~~W........SS#
13  ########~~~~~~~~~~~~~~~~W..$.....SS#
14  ########~~~~~~~~~~~~~~~~W...*......#
15  ########~~~~~~~~~~~~~~~~W..........#
16  ########~~~~~~~~~~~~~~~~#..........#
17  ####################################
```

| Key | Meaning | Key | Meaning |
|---|---|---|---|
| `#` | wall | `.` / `,` | indoor / outdoor floor |
| `+` | door | `~` | open to the gym below |
| `@` | spawn | `C` | traffic cone: plant the fire exit |
| `X` | fire exit | `=` | concrete barrier (jump) |
| `b` / `\|` | boom gate button / boom gate (sprint) | `i` / `F` | intercom / front door (quick-chat) |
| `T` | Time-Out Corner | `c` | cover: crates, vaulting horses |
| `h` | cardboard hero cutout | `M` | monitor showing the live lever |
| `L` | lever bank (5) | `v` | vent with a button (Shrink) |
| `^` | ceiling handle (Stretch) | `!` | scoreboard buzzer, 10 m up |
| `*` | fusion spot | `B` | BUDDY, the high-five dummy |
| `%` | cage bars | `s` / `a` | Simulated Steve / ART button |
| `D` | shutter (Grow lifts, Phase passes) | `S` | stairs |
| `W` | office window over the gym | `$` | the Mug |
| `1`-`6` | sample dispensers: 1 Shrink, 2 Stretch, 3 Doodle, 4 Swap, 5 Grow, 6 Phase | `g` | guard start |

## Flow at a glance

| # | Where | Teaches | Keys | Time |
|---|---|---|---|---|
| 1 | Staff Car Park | Move, look, jump, sprint, plant an escape, quick-chat | WASD, mouse, Space, Shift, E, T | 1.5 min |
| 2 | Hallway of Sneaking | Vision cones, cover, timing, ping | Middle mouse | 1 min |
| 3 | Trust Exercise Room | Split information: one reads, one acts | Middle mouse, E | 0.5 min |
| 4 | Sample Lab | Pick up and drop powers, Shrink, Stretch | E, Q, left / right mouse | 1.5 min |
| 5 | Gymnasium | High-five fusion (Pocket Rocket) | F | 1 min |
| 6 | Arts & Crafts | Doodle, Swap | left / right mouse | 1.5 min |
| 7 | Heavy Lifting Bay | Grow, Phase, and their quirks | left / right mouse | 1 min |
| 8 | The Boss's Office | Take the prize, 30 s getaway | E | 0.5 min |

A step is done for the whole team when any one hero does it, so four players never queue. Dispensers refill, so everyone can still try every power.

## Objectives

**Main:** leave with the Mug.
**Side (shown on the run screen):**
- "Forward planner": wedge the fire exit before going in.
- "Model trainee": never visit the Time-Out Corner.
- "Voided warranty": discover a second fusion.
- "Pied": pull a wrong lever. (Counts as a win. Everyone should see the pie.)

## Room by room

Brenda's line for each step is in the JSON under `tutorial_steps[].brenda`. A few are quoted here.

### 1. Staff Car Park
Heroes spawn at the east end, right next to the fire exit `X` and a lonely traffic cone `C`.

- **Plant (optional).** Interact with the cone to wedge the fire exit open. Brenda: *"Heroes like to prop doors open for later. If you see a cone in a door, it is probably nothing."* Nothing forces it. Teams that skip it find out why it mattered in the last 30 seconds.
- **Jump.** A row of concrete blocks, 1 m high. *"A hero would JUMP this barrier with the SPACE bar. You will use the gate. The gate is broken."*
- **Sprint.** A button opens the boom gate for 2.5 s. It is 18 m away: walking takes 3 s, sprinting takes 2 s. Miss it and the arm bonks you backwards, no damage. Once anyone is through it stays up.
- **Quick-chat.** The front door has a voice intercom: *"Staff only. Say something a henchman would say. Press T."* Any quick-chat line opens it. The intercom answers each one: "Looks clear!" gets *"Agreed."*, "Sorry!" gets *"Apology accepted, come in."*, "Need a hand!" gets *"Don't we all."*

### 2. Hallway of Sneaking (Training Aid)
One guard, **Trainee Trevor**, laps a crate island. His cone is drawn on the floor in this level only (a "training aid" projector on his hat), so players learn its true shape.

- Keep the crates between you and Trevor, or move while he reads his clipboard (2 s) or arrests the cardboard hero cutout (3 s, every lap, with full commitment).
- **Ping.** Middle mouse on Trevor outlines him through walls for 6 s for the whole team. *"Heroes point at things with the MIDDLE MOUSE BUTTON so their friends can see them too. Rude."*
- **Caught** (seen for 1.5 s): Trevor blows a whistle and walks you to the **Time-Out Corner** in Reception, a square of tape and one velvet rope. A teammate unhooks it in 2 s. With nobody free, it lets you go after 5 s. This is the holding cell and rescue, taught at zero cost.

### 3. Trust Exercise Room
Five levers on the north wall. A monitor in the far corner shows which one is live, readable only from within 3 m, and the live lever changes every 12 s. One hero reads and pings, another pulls. This is pillar 3 (nobody sees everything) in 30 seconds.

A wrong lever opens a wall flap and delivers a cream pie. No alarm. Brenda: *"Henchmen fail this for hours."*

### 4. Sample Lab
Two dispensers: **Shrink** and **Stretch**. Press E to take one; each hero has two slots, on left and right mouse. Q drops one. The door to the gym has two locks:

- **Shrink:** a vent in the south wall, 0.5 m high, with a button at the end. Quirk on show: teammates can step on you in the doorway, and will.
- **Stretch:** a pull handle on the ceiling, 5 m up, past any jump. Quirk on show: two stretchers grabbing it together tangle and have to walk apart.

Both powers fit in one hero's two slots, so a solo player does both.

### 5. Gymnasium: the high-five
A double-height gym. **Coach Carl** jogs slow laps and stops for 5 s at the water cooler. High on the north wall, 10 m up, is the scoreboard with a big red buzzer. Stretch reaches 7 m. A target is painted on the floor under it.

Brenda: *"Never, ever HIGH-FIVE with F while holding two different samples. The result is called a FUSION and it voids the warranty."*

- A hero with Shrink and a hero with Stretch stand within 2 m and both press **F** within half a second: **Pocket Rocket**. The stretcher fires the shrunk hero at the buzzer. It opens Arts & Crafts and the Heavy Lifting Bay.
- A sign by the target shows the recipe as two icons and a clapping hand. Wrong pairs get "???" and both heroes fall over, which the sign also shows.
- **BUDDY** stands by the target: a crash-test dummy on a spring base with a sticker reading HERO (SIMULATED). Solo, he holds whichever half you lack and high-fives back. In co-op he stays folded unless someone sends "Need a hand!" at the pad.
- Launching inside Coach Carl's cone gets you caught. Wait for the water cooler.

### 6. Arts & Crafts
- **Doodle.** **Donut Doug** stands in front of the Swap dispenser and will not move. Draw a donut where he can see it: doodles are real for 10 s, for guards too. He walks over and eats it. It vanishes in his hand. He looks at his hand for a while.
- **Swap.** A barred cage with no door holds **Simulated Steve** (a dummy in a cape) and the ART button. Swap with Steve to get in, press the button, swap again to get out. In co-op, a friend outside can pull you out instead, and the momentum quirk shows up on its own: swap someone mid-sprint and they arrive sprinting into the bars.

The ART button unlocks the shutter in the next room.

### 7. Heavy Lifting Bay
- **Grow.** Lift the shutter and hold it. Friends walk under. The lifter does not fit under it, or back through the door to the gym. *"Does not fit through doors. We have ordered bigger doors."*
- **Phase.** So the lifter lets go and walks through the shutter instead. Anything held drops on the near side. *"You will drop whatever you are holding. Yes, that too."*

Solo, the same two steps happen to one hero in a row, which is the joke.

### 8. The Boss's Office and the getaway
Up the stairs: a desk, motivational posters of The Collector, a window down into the gym, and **the Mug**. The receipt is under it.

Lifting it starts a 30 s self-destruct (40 s solo), announced by a party horn because the siren was not in the budget. The mug is full of cold coffee, so whoever carries it cannot sprint.

| t (s) | What happens |
|---|---|
| 0 | Party horn, sprinklers. The shutter rolls up by itself. The fire exit stays shut unless planted |
| 5 | Office ceiling tiles and posters fall |
| 10 | The stairs flatten into a slide: faster down, no way back up |
| 15 | The scoreboard lands on the rocket pad. Coach Carl keeps jogging |
| 22 | Reception ceiling sags, the Time-Out rope falls over |
| 30 | The Annex folds flat like a cardboard box |

| Escape | Route | Time carrying the mug |
|---|---|---|
| **Fire exit** (cone planted) | Office, stairs, out the door | ~6 s |
| **Long way** (no plant) | Office, stairs, bay, across the gym, Reception, front door | ~20 s |
| Long way with **The Big Door** (Doodle + Grow) | Draw a door on the bay's south wall `*`, walk into the car park | ~10 s |
| **Elevator** (Grow + Phase) | Sink from the office floor `*` into the bay, skipping the stairs | saves ~3 s |

If the timer runs out, the heroes are put back in the office with the mug on the desk and Brenda says *"And that is what failure feels like. From the top."* The level cannot be lost. On the way out the results screen prints a **Certificate of Henchman Orientation** with each player's name spelled slightly wrong, and the newspaper reads *"MUG STOLEN FROM TRAINING ANNEX. BOSS 'FINE, ACTUALLY'."*

## Guards

| Id | Name | Room | Patrol | Weak spot |
|---|---|---|---|---|
| g1 | Trainee Trevor | Hallway of Sneaking | Laps the crate island, 1.6 m/s | Clipboard (2 s), arrests a cardboard cutout (3 s) |
| g2 | Coach Carl | Gymnasium | Laps the gym, 1.5 m/s | Water cooler, 5 s facing the wall |
| g3 | Donut Doug | Arts & Crafts | Static, in front of the Swap dispenser | Donuts, including drawn ones |

Alarm only goes to 1 (suspicious) and falls back to calm after 20 s. No lockdown in this level.

## Where each lesson lands

| Lesson | Quiet use shown | Quirk shown |
|---|---|---|
| Shrink | Vent button | Stepped on in the lab doorway |
| Stretch | Ceiling handle | Two stretchers tangle |
| Doodle | Donut for Doug | Guards believe doodles; they vanish after 10 s |
| Swap | In and out of the cage | Keeps momentum, into the bars |
| Grow | Hold the shutter | Fits under nothing |
| Phase | Through the shutter | Drops what you hold (the mug, in the getaway) |
| Pocket Rocket | Scoreboard buzzer | "???" pratfall for wrong pairs |
| The Big Door, Elevator | Optional getaway shortcuts | Found by experiment, not prompted |

The loud use of each tool (pillar 2) is left for Level 01 on purpose. The tutorial only has to make each power feel good once.

## Comedy beats (planned, not hoped for)
1. Brenda teaching henchmen what heroes do, and being obeyed by the wrong audience.
2. The intercom replying to every quick-chat line.
3. Trevor arresting cardboard, every lap.
4. The Time-Out Corner: one rope, honour system.
5. The cream pie lever.
6. BUDDY's spring-loaded high-five, and his HERO (SIMULATED) sticker.
7. Doug staring at the hand a donut used to be in.
8. Simulated Steve standing outside the cage after the swap, looking like he escaped.
9. The Grown hero holding the shutter for everyone and then not fitting under it.
10. A party horn for a siren. Stairs that become a slide.
11. Phasing through the fire exit and leaving the mug behind, upright, not a drop spilled.
12. The misspelled certificate.

## Player counts
- **1 player:** BUDDY is the fusion partner. In the Trust room you read, ping, and walk over (the ping outlasts the trip). Swap goes through Steve. Time-out releases itself after 5 s. Getaway is 40 s.
- **2 players:** the designed size. One Shrink and one Stretch for the fusion; reader and puller in the Trust room.
- **3 to 4 players:** shared step completion keeps the pace. Refilling dispensers let everyone play with each power, and the extra pairs are who discover the "???" pratfall, The Big Door and Elevator.
- Late joiners spawn in the car park with every opened door already open.

## Building it (notes for the code thread)
- Geometry fits `LevelBuilder`: 10 room rects, 2 m cells, 6 m walls, gym ceiling at 12 m. About 60 boxes plus props.
- `tutorial_steps[]` is new in this level's JSON: ordered steps with `teaches`, `input`, `complete_when`, the narrator line, and a `solo` note where the step changes alone. A small TutorialDirector on the host can walk the list and replicate the current step.
- Needs beyond the current code: refilling dispensers (`refills`), lever bank with a rotating live lever, intercom that listens for quick-chat, timed boom gate, hold-to-lift shutter, cage with a Swap-target dummy, BUDDY (a scripted high-five partner), ping tagging on guards, and the no-sprint carry flag on the prize. Guards, holding cell, fusion spots and the collapse script are shared with Level 01.
- Speeds used for the timings: walk 6 m/s, sprint 9 m/s (from `player.gd`).

## Design choices to check
- **Dispensers instead of single canisters.** Decision #7 has one-use canisters. A tutorial where one player takes Shrink and three watch teaches one player, so samples refill here only.
- **Ping tags guards.** Not written down anywhere yet. Pinging a guard outlines him through walls for 6 s for the team. If that is too strong for real levels, keep it as a tutorial-only "training aid".
- **BUDDY.** Solo players otherwise never see a fusion in the tutorial. He exists only in this level.
- **The mug blocks sprinting.** Without it the getaway is over in under 10 s at sprint speed and the cone would not matter.
- **Loud uses are not taught.** Left to Level 01 to keep this under 10 minutes.
- **Offered, not forced.** Suggest the menu offers Orientation Day on first launch and the host can skip it.
