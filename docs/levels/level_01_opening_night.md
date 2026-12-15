# Level 01: Opening Night

**Villain:** The Collector. **Lair:** his private museum, the night it opens to the public, while he is across town at its gala.
**Length:** 12 to 18 minutes. **Players:** 1 to 4 (tuned for 4, notes for fewer at the end).
**Data:** [`level_01_opening_night.json`](level_01_opening_night.json) is the source of truth for every room, door, guard and timing below. The maps here are rendered from it.

## The pitch for this level

The Collector has turned his lair into a museum about himself. Every confiscated power is on show behind glass with a little brass plaque. A ten-metre statue of him stands in the atrium. The gift shop sells mugs of his face. Tonight the place is empty except for six bored guards, because everyone who matters is at the gala.

You walk in, take back the powers, steal his prized Centerpiece (a fridge-sized snow globe with a tiny model of the city inside, his plan for it is never explained), and leave the way you planned to leave. Lifting the Centerpiece triggers the lair's self-destruct: 90 seconds.

It teaches the whole slice in one run: plant an escape, enter as the Big Guy or sneak, pick up powers in a sensible order, high-five your first fusion, split information to open the vault, then cash in your plant during the collapse.

## Maps

1 character = 2 m. North is up, the street is south. `y` is 0 m on the ground floor, 6 m upstairs, 12 m on the roof.

```
== GROUND FLOOR ==
    0000000000111111111122222222223333333333
    0123456789012345678901234567890123456789
 0  ########################################
 1  #......K.....#............#......#.....#
 2  #............#.g..........#......#.....#
 3  #...1....2...#............#......#.....#
 4  #............#............#......#.....#
 5  #............#............####+#####X###
 6  #............+............#............#
 7  #............#............#............#
 8  #............#............#............#
 9  #SS..........#............#....g.......#
10  #SS..........#....AAAA....+....c.......#
11  #SS..........#....A4AA....#............#
12  ######+#######....AAAA....#............#
13  #............#....AAAA....#.....t......#
14  #............#............#............#
15  #............#.....*....SS#............#
16  #............#..........SS#...g........#
17  #.L..........#..........SS#............#
18  #............#..........SS#............#
19  ######D###v######################F######
20  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,E,,,,g,,,,,,
21  ,,,,C,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
22  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
23  ,,,,,,,,,,,,,,,,,,,,B,,,,,,,,,,,,,,,,,,,
24  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
25  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
26  ,,@@@@,,,,,,3,,,,,,,,,,,,,,,,,,,,,,,,,,,
27  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,

== UPPER FLOOR ==
    0000000000111111111122222222223333333333
    0123456789012345678901234567890123456789
 0  ########################################
 1  #..MMMM...L..#....=.......#............#
 2  #....g.......#....=......k#............#
 3  #............+....=.......W..5......6..#
 4  #.....*......#....=.......#............#
 5  #............#######+######............#
 6  #............#............#............#
 7  #SS..........#.g..........#............#
 8  #SS..........#..~~~~~~~~..#.....$......#
 9  ##############..~~~~~~~~..#............#
10  ##############..~~~~~~~~..#............#
11  ##############..~~~~~~~~..#............#
12  ##############..~~~~~~~~..#............#
13  ##############..~~~~~~~~..######*#######
14  ##############..~~~~~~~~..#,,,,,,,,,,,,#
15  ##############..~~~~~~~~SS#,,,,,,,,,,,,#
16  ##############..~~~~~~~~SS+,,,,,,,,,,,,#
17  ##############..........SS#,,,,,,,,,,,,#
18  ##############H.........SS#,,,,,,,,,,Z,#
19  ########################################

```

| Key | Meaning | Key | Meaning |
|---|---|---|---|
| `#` | wall | `.` / `,` | indoor / outdoor floor |
| `+` | door | `~` | open to the floor below (atrium void) |
| `F` | front door (doorman) | `D` | dock shutter (lever L2 or Grow) |
| `v` | vent (Shrink only) | `t` | staff turnstile (keycard) |
| `W` | vault door | `k` | vault keypad |
| `M` | monitors showing the vault code | `=` | laser grid |
| `K` | gallery card reader | `c` | staff keycard on the desk |
| `L` | lever (upper: case release, ground: dock shutter) | `S` | stairs |
| `H` | ladder to roof hatch | `E` | fire escape (bottom rung 3 m up) |
| `A` | statue of The Collector (10.5 m) | `X` | holding cells |
| `B` | laundry van with the Big Guy suit | `@` | spawn |
| `C` / `Z` | plant spot: getaway car / zipline | `*` | fusion spot the level is tuned around |
| `1`-`6` | canisters: 1 Shrink, 2 Stretch, 3 Doodle, 4 Swap, 5 Grow, 6 Phase | `$` | the Centerpiece |
| `g` | guard start (see patrols) | | |

Roof (not drawn): flat, reached by the fire escape or the roof hatch. The skylight sits over the statue (cols 18 to 21, rows 10 to 13). Drop through it and you land on the statue's head, 1.5 m below the glass.

## Flow at a glance

| Act | Where | Goal | Time |
|---|---|---|---|
| Ride In | Gala Street | Grab Doodle from the news box, plant ONE escape, pick an entry | 2 to 3 min |
| Entry | Front door, dock, or skylight | Get inside without raising the alarm | 1 to 2 min |
| Gallery | Hall of Borrowed Glory | Open the cases: Shrink and Stretch | 2 to 3 min |
| Atrium | Atrium of Me | First fusion (Pocket Rocket) to grab Swap from the statue's crown | 1 to 2 min |
| Vault | Security office + Laser Hall | One reads the code, one crosses the lasers and types it | 3 to 4 min |
| Vault | The Vault | Grow and Phase, then lift the Centerpiece | 1 min |
| Getaway | Back out | 90 s collapse, use the plant (or the long way) | 1.5 min |

## Objectives

**Main:** escape with the Centerpiece. At least one hero holding it must leave the lair before 90 s.
**Side (shown on the run screen):**
- Take back all 6 powers.
- Discover a fusion.
- Leave nobody in the holding cells.
- "Ghost": never go above alarm 0 (bragging line on the newspaper).

## Act by act

### 1. Ride In: Gala Street
Players spawn at the west end of the street. The run screen shows the informant's tip: *"Henchman Gus hides his doodle pen in the news box. Don't tell him I told you."*

- **Doodle canister** (`3`) in the news box. Free. It's the only power you start with, so it does the work: draw a ladder up the fire escape `E`, or draw a ramp.
- **Plant ONE escape** (the second plant spot locks once one is used):
  - **Getaway car** `C`: two players push a parked ice-cream truck into the dock alley (6 s, it plays its jingle the whole time; the doorman doesn't care).
  - **Zipline** `Z`: climb the fire escape to the Statue Terrace and hook a line across to the hotel opposite. Needs the Doodle ladder, a teammate boost, or later powers.
- **Pick an entry:**
  - **Front door as the Big Guy.** The laundry van `B` holds a henchman suit. 2+ players climb in.
  - **Loading dock.** The vent `v` is Shrink-only (you don't have it yet), so the real way is the shutter `D`, opened from inside. One hero climbs the fire escape, crosses the roof, drops in through the skylight and runs to the dock lever `L2` while the rest wait. Good for 2 players.
  - **Skylight.** Everyone goes up. Quiet, but you land on the statue in the middle of the atrium patrol.

### 2. Entry: the Big Guy in the lobby
The tutorial moment for the Big Guy. Doorman Dale (`g1`) waves him in if he walks straight. Inside:
- **Head** picks lines to Desk Darlene (`g2`). Best lines: *"I'm the new guy."* *"Is that a cake in the break room?"* (she leaves the desk for 8 s). Worst: *"Nice museum. Where's the vault?"* (+suspicion).
- **Arms** grabs the staff keycard `c` off the desk while she's distracted, then swipes the turnstile `t`.
- **Hat** sees Gary (`g3`) coming through the atrium door and calls "wait".
- **Legs** walks into the turnstile twice. Every group does this.

The keycard also opens the gallery cases (`K`) and the staff door at the top of the back stair. If the suit falls apart, everyone is in the lobby at alarm 1: not a failure, just louder.

### 3. Gallery: Hall of Borrowed Glory
Two display cases: **Shrink** (`1`) and **Stretch** (`2`), each with a brass plaque ("SHRINK. Confiscated from a man who would not stop hiding in my soup."). Three ways to open them:
- **Quiet:** swipe the keycard at reader `K`.
- **Quiet, team:** someone goes up the back stair to the security office and pulls the case release `L1` while the others wait by the cases. (Needs the keycard or a Doodle door for the staff door.)
- **Loud:** smash the glass. Alarm +1. Gary comes running from wherever he is.

Gary (`g3`) walks lobby, atrium, gallery and back on a long loop, waiting 4 s at the dock door. The loop is long on purpose: about 45 s between visits, enough to finish the gallery if you start right after he leaves.

### 4. Atrium of Me: first fusion
The statue of The Collector, arms raised in triumph, 10.5 m tall. **Swap** (`4`) sits in his crown.
- **Pocket Rocket** (Shrink + Stretch, at `*` in front of the statue): the stretcher fires the shrunk hero straight up into the crown. This is where most teams discover high-fiving. A sign at the statue's base reads *"No climbing. No launching people."*, which is a hint.
- **Stretch alone:** grab the crown from the mezzanine rail (upstairs, 4.5 m up and 7 m across). Slower, but fine.
- **From above:** anyone who came in through the skylight already stood on it.

Shelly (`g4`) walks the atrium floor and stops for 3 s at the south end to admire the statue, facing it. That's the one time she's looking at exactly what you're doing. Mezz Morris (`g5`) circles the mezzanine above.

### 5. The Vault approach: split knowledge
The vault door `W` needs a 3-digit code typed on keypad `k`. The code is random per run and appears only on the monitors `M` in the security office, readable from within 3 m. The keypad is on the far side of the laser grid `=`. So one hero reads, one types, and they talk.

- **Monitor Mo** (`g6`) sits in front of the monitors for 20 s, then walks the Laser Hall to check the vault door and comes back. Wait for him, or **Doodle a donut** on the floor: Doodles are real for guards too, he walks over and eats it (it vanishes after 10 s, so he looks very confused).
- **The lasers** (beams at 0.6, 1.1, 1.6 m):
  - **Shrink:** crawl under.
  - **Swap:** once ONE hero is across, Swap brings anyone else over. Swap keeps momentum: if your teammate was sprinting when you swapped, you arrive sprinting, straight into the vault door. Funny every time.
  - **Loud:** walk through. Alarm +1.
- **Two wrong codes** = alarm +1. At **alarm 2 (lockdown)** the vault code changes and is shown on every TV in the lair, so anyone can read it. Going loud trades stealth for speed.

### 6. The Vault
Pedestals with **Grow** (`5`) and **Phase** (`6`), and the **Centerpiece** (`$`) in the middle under a spotlight, with velvet ropes.
- The Centerpiece is heavy: 2 normal heroes carry it at 60% speed, or 1 Grown hero at full speed.
- Grow doesn't fit through doors. The vault door is a normal door. Whoever grows in here learns this right away.
- Phase drops what you hold. A hero carrying the Centerpiece who phases drops it **through the floor** into the lobby below. Sometimes that's the plan ("catch!").

Lifting the Centerpiece starts the collapse.

## Getaway: 90 seconds

At `t=0` a siren starts, the front door shutter drops and the lasers short out.

| t (s) | What falls | What it means |
|---|---|---|
| 0 | Siren, front door shutter, lasers off | The long way now goes through the gift shop |
| 10 | Vault floor around the pedestals | Holes into the lobby. Falling = 6 m drop, you're fine but now downstairs |
| 25 | Laser Hall floor splits, 4 m gap at cols 21 to 22 | Sprint jump clears it (about 6 m). Doodle plank, Stretch, Swap or Pocket Rocket for anyone carrying |
| 40 | Security office ceiling | Back stair still open, monitors gone |
| 50 | Mezzanine west side | Only the east walkway to the terrace door is left |
| 60 | Statue topples east | Makes a ramp from the atrium floor to the terrace door: a lucky second chance |
| 70 | Gallery floor, in strips north to south | Car route gets tight |
| 80 | Lobby chandelier, gift shop shelves | Plush toys of The Collector everywhere |
| 90 | Lair folds in | Anyone inside is captured. Win if one hero got the Centerpiece out |

**Routes** (brisk times for 2 heroes carrying):

| Escape | Route | Time | Fusion shortcut |
|---|---|---|---|
| Zipline | Vault, Laser Hall, mezzanine, terrace, zip | ~35 s | **The Big Door** (Doodle + Grow) on the vault's south wall `*` opens straight onto the terrace: ~12 s. The Grown hero walks the Centerpiece through it at full speed. |
| Getaway car | Vault, Laser Hall, security office, back stair, gallery, dock | ~40 s | **Elevator** (Grow + Phase) at `*` in the security office sinks the group straight into the gallery: saves ~8 s and the stairs. |
| Long way (no plant) | Vault, Laser Hall, mezzanine, atrium stairs, lobby, gift shop window, street | ~70 s | None. Hard but possible, which is the point of planting. |

Planting is worth about 30 seconds. A team that skipped it can still win, sweating.

## Guards

Six guards, simple patrol + vision cone (decision #10). Speeds are walking pace, cells as on the map.

| Id | Name | Floor | Patrol | Weak spot |
|---|---|---|---|---|
| g1 | Doorman Dale | street | Static at the front door, sweeps 70° every 6 s | Sneezes every 30 s (2 s blind) |
| g2 | Desk Darlene | ground | Static at the lobby desk | Talks to the Big Guy; leaves for cake |
| g3 | Gary | ground | Lobby, atrium, gallery, waits 4 s at dock door, back. ~45 s per visit | Long loop: time the gallery |
| g4 | Shelly | ground | Atrium perimeter, 3 s stop facing the statue | Never looks up |
| g5 | Mezz Morris | upper | Loops the mezzanine | Fixed loop, easy to read from the atrium floor |
| g6 | Monitor Mo | upper | Sits at monitors 20 s, walks to the vault door and back | Can't resist a snack |

**Alarm levels**
- **0 calm.**
- **1 suspicious:** guards +25% speed and wider cones, doorman checks everyone, Big Guy suspicion fills twice as fast.
- **2 lockdown:** guards chase on sight, shutters drop on the two atrium doors (pass with Phase, Grow, or a Doodle door), the vault code changes and goes on every TV.

Caught heroes go to the holding cells `X` off the lobby. Any teammate opens the bars from outside (2 s). The cells are right next to the Big Guy's route, so a rescue is quick if you're in the suit, and a nervy detour if not.

## Where each power gets its moment

| Power | Quiet use here | Loud use here | Quirk moment |
|---|---|---|---|
| Doodle | Ladder up the fire escape; donut for Monitor Mo | Doodle a door through a lockdown shutter | Guards use your doodled ladder too |
| Shrink | Crawl under the lasers | Getaway: slip out the dock vent `v` without opening the shutter | Teammates and Shelly can step on you |
| Stretch | Grab the crown from the mezzanine rail | Swing over the 25 s gap | Two stretchers grabbing the same rail tangle together |
| Swap | Bring teammates across the lasers | Swap with whoever is ahead in the getaway | Keeps momentum: arrive sprinting into a wall |
| Grow | Carry the Centerpiece at full speed | Getaway: lift the dock shutter or smash through the gift shop | Stuck in the vault doorway |
| Phase | Getaway: walk through the vault's south wall onto the terrace | Getaway: through a lockdown shutter | Drops the Centerpiece through the floor |

| Fusion | Moment |
|---|---|
| Pocket Rocket (Shrink + Stretch) | Launch into the statue's crown for Swap. Also clears the 25 s gap with a passenger |
| The Big Door (Doodle + Grow) | Vault wall to terrace: the zipline shortcut |
| Elevator (Grow + Phase) | Security office down to the gallery: the car shortcut. Or straight down through a vault hole into the lobby for the long way |

## Comedy beats (planned, not hoped for)
1. The ice-cream truck jingle while pushing it into place.
2. The brass plaques. Every case, the statue and the Centerpiece have one, all in The Collector's voice.
3. Legs walking the Big Guy into the turnstile.
4. "No launching people" sign right where you launch people.
5. Monitor Mo eating a doodled donut that vanishes in his hand.
6. Swap momentum into the vault door.
7. The Grown hero stuck in the vault doorway holding a snow globe.
8. Phase dropping the Centerpiece onto Desk Darlene's desk.
9. The statue falling over and becoming the escape ramp.
10. The gift shop collapse: a wave of plush Collectors.
11. Newspaper headlines that pick from the run: *"MUSEUM'S OPENING NIGHT ENDS WITH SNOW GLOBE THEFT"*, *"STATUE OF LOCAL VILLAIN USED AS RAMP"*, *"ICE CREAM TRUCK FOUND AT CRIME SCENE"*.

## Fewer players
- **1 player:** no Big Guy (needs 2). Skylight or dock entry. Pocket Rocket and other fusions need a partner, so solo uses the Stretch rail for Swap and the Shrink crawl for the lasers. The code reader and typist are the same person: the monitors show the code for 15 s after you leave the office. Collapse is 110 s.
- **2 players:** the Big Guy works with merged roles (Legs + Arms, Head + Hat). Every fusion is possible.
- **3 players:** as 4, one fewer carrier.

## Building it (notes for the code thread)
- Geometry fits `LevelBuilder`: every room rect becomes floor + walls, 2 m cells, 6 m walls. Gray-box colours: navy walls, gold for canisters and the Centerpiece, red for lasers and alarm props.
- Needs beyond the current code: laser grid, keypad + code display, display cases, carryable heavy prize, collapse script reading `collapse[]`, holding cells, guard routes from `guards[].route`. Everything else (doors, levers, interactables, revive) exists or is already planned.
- Performance: the whole lair is about 160 boxes plus props. The statue is the only unique mesh. Well under budget.

## Design choices to check
- **Some canisters outside the vault.** Decision #7 puts every canister in the vault. That means nobody has powers until the very end, so the caper would have no power moments. Here Doodle is in the street, Shrink and Stretch in the gallery, Swap on the statue, and only Grow and Phase in the vault. This matches the design doc's "mostly in the vault, some scattered" and the villain's ego.
- **One plant only.** Decision #11 says plant ONE of two escapes, so the second plant spot locks.
- **Lockdown makes the code public.** Pillar 4: a loud team should still have a path.
