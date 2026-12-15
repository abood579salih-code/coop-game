# Level 02: Borrowed Time

**Villain:** Madame Minute. **Lair:** Minute Manor, a clock-tower mansion where every room runs on its own time, the night she is across town at a gala (arriving fashionably late, for once on purpose).
**Length:** 16 to 22 minutes. **Players:** 1 to 4 (tuned for 4, notes for fewer at the end).
**Data:** [`level_02_borrowed_time.json`](level_02_borrowed_time.json) is the source of truth for every room, door, guard, time speed and timing below. The maps here are rendered from it.

## The pitch for this level

Madame Minute has never been late and never forgiven anyone who was. Her manor keeps time the way she does: strictly, and differently in every room. The Slow Parlour runs at half speed. The Sprint Hall runs at double. The Stopped Ballroom has not moved since 8:15 on a Tuesday in March. Guards, doors, falling vases and your own Doodles all follow the room they stand in. You do not. You are the only thing in the building that keeps the same time everywhere, and that is your whole advantage.

Her prize is **The Spare Minute**, a wardrobe-sized hourglass holding one extra minute nobody asked for (the sand falls up). It sits in the Hour Safe, behind the Midnight Vault, which opens exactly once a night: at **midnight in the vault's own time zone**. The vault clock is driven by a brass pendulum bob you must carry between rooms, speeding it, slowing it and freezing it until it hits 12:00 on the dot. Then three clocks in three time zones hand you the safe code, one digit each.

All the while, a **Villain ETA clock** counts down on every TV: Madame is leaving the gala. Stall her and you have time. Run late and she walks in, and she is the one person here who can't be slowed, sped up or stopped.

New here: **time zones**, the **Villain ETA clock** and **the Monologue**, the powers **Speed** and **Rewind**, and the fusion **Echo Army**.

## Maps

1 character = 2 m. North is up, the street is south. `y` is 0 m on the ground floor, 6 m upstairs, 12 m on the roof. Time speeds are in the table after the maps. Upper floor and roof maps stop at row 23 (rows 24 to 29 are outside the manor).

```
== GROUND FLOOR ==
    00000000001111111111222222222233333333334444
    01234567890123456789012345678901234567890123
 0  ############################################
 1  #..........#.........v..........#..........#
 2  #..1.....v.#....................#.g......v.#
 3  #..........#....................#.......O..#
 4  #..........#....................#..........#
 5  #....O.....+....................+.....7....#
 6  #..........#....................#..........#
 7  #..........#....................#..........#
 8  #...g...m..#....................#...m......#
 9  #..........#....................#..........#
10  #..........#....................#..........#
11  #####+######........*........SS.#####+######
12  #..........#............O....SS.#..........#
13  #........v.#....................#..........#
14  #..m.......##########+###########.......!..#
15  #.....g....#..v...........#.....#..........#
16  #..........#.g............#.....#..........#
17  #....8.....#..............#.....#..........#
18  #..........#..............+.....#..........#
19  #..........#..............#.....#........2.#
20  #SS.....O..#..............#.....#SS........#
21  #SS........+..............#.....#SS........#
22  #SS........#..............#.....#SS........#
23  ######H########w#####F#################P####
24  ,,,,,,,,,,,,,,,,,,,,,,g,,,,,,,,,,#,,,,,,,,,,
25  ,,,,!,,,,,,,,,,,,,,,,,,,,,,,,,!,,#,,,,,,,,,,
26  ,,,,,,,,3,,,,,Y,,,,,,,,,,,,,,,,,,#,,,,,,,,,,
27  ,,@@@@,,,,,,,,,,,,,,,,,,,,,,T,,,,f,,,,,,,,,,
28  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,#,,,,,,,,,,
29  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,#,,,,,,,,,,

== UPPER FLOOR ==
    00000000001111111111222222222233333333334444
    01234567890123456789012345678901234567890123
 0  ############################################
 1  #..........#.................SS.##........##
 2  #..!....4v.#.................SS.##...$....##
 3  #...g......#....~~~~~~~~~~~~....##........##
 4  #..........#....~~~~~~~~~~~~....#####I######
 5  #..........+....~~~~~~~~~~~~....#..C..k....#
 6  #..........#....~~~~~~~~~~~~....#........v.#
 7  #..........#....~~~~~~~~~~~~....V..........#
 8  #..........#....~~~~~~~~~~~~....#..5....6..#
 9  #..........#....~~~~~~~~~~~~....#.L........#
10  #..........#....~~~~~~~~~~~~....#.....*....#
11  #####+######.................SS.#####X######
12  #..........+.................SS.#..........#
13  #..........#....................#........v.#
14  #..........##########+###########..........#
15  #..........#....................#..........#
16  #..........#..g.................#..........#
17  #....=.....#....................#..........#
18  #..........+....................+..........#
19  #..........#....................#..........#
20  #SS........#....................#SS........#
21  #SS........#...!................#SS........#
22  #SS........#...v................#SS........#
23  ############################################

== ROOF AND CLOCK TOWER ==
    00000000001111111111222222222233333333334444
    01234567890123456789012345678901234567890123
 0  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
 1  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,SS,,,,,,,,,,,,
 2  ,,,,,,,,,,,,,,################SS,,,,,,,,,,,,
 3  ,,,,,,,,,,,,,,#.g....*.......#,,,,,,,,,,,,,,
 4  ,,,,,,,,,,,,,,#...~~~~~~~~...#,,,,,,,,,,,,,,
 5  ,,,,,,,,,,,,,,#.!.~~~~~~~~.!.#,,,,,,,,,,,,,,
 6  ,,,,,,,,,,,,,,+...~~~~~~~~...+,,,,,,,,,,,,,,
 7  ,,,,,,,,,,,,,,#...~~~~~~~~...#,,,,,,,,,,,,,,
 8  ,,,,,,,,,,,,,,#...~~~~~~~~...#,,,,,,,,,,,,,,
 9  ,,,,,,,,,,,,,,#...~~~~~~~~...#,,,,,,,,,,,,,,
10  ,,,,,,,,,,,,,,#......!.......#,,,,,,,,,,,,,,
11  ,,,,,,,,,,,,,,################,,,,,,,,,,,,,,
12  ,,,,,,,,B,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
13  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
14  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
15  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
16  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
17  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
18  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
19  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
20  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
21  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
22  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
23  ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
```

| Key | Meaning | Key | Meaning |
|---|---|---|---|
| `#` | wall | `.` / `,` | indoor / outdoor floor |
| `+` | door | `~` | open to the floor below (Grand Hall shaft) |
| `F` | front door (Tick) | `w` | lobby window (loud, or opens in collapse) |
| `P` | platform gate to the tram yard | `f` | yard fence gate (locked) |
| `V` | Midnight Door (vault clock) | `I` | Hour Safe door (3-digit code) |
| `X` | one-way emergency exit, opens at collapse | `H` | bakery hoist to the roof |
| `S` | stairs | `Y` | dry-cleaner's van with the Inspector coat |
| `O` | regulator cradle (bob seat). The bob starts in the Grand Hall one | `m` | mantle clock (chimes a code digit) |
| `C` | vault clock face | `k` | Hour Safe keypad |
| `L` | clock reset lever | `v` | ETA TV |
| `!` | stall job (cones, stamp, phone, cake tube, three gear brakes) | `=` | the Minute Hand sweeper (centre mark) |
| `T` / `B` | plant spots: night tram / gala balloon | `*` | fusion spot the level is tuned around |
| `1` to `8` | canisters: 1 Shrink, 2 Stretch, 3 Doodle, 4 Swap, 5 Grow, 6 Phase, 7 Speed, 8 Rewind | `$` | The Spare Minute |
| `g` | guard start (see patrols) | `@` | spawn |

The extraction line for the long way is the west end of the street (cols 0 to 1, rows 24 to 29).

**Time zones** (everything inside the room runs at this speed, you don't):

| Room | Floor | Speed | Notes |
|---|---|---|---|
| The Slow Parlour | ground | 0.5x | Hank, the Shrink music box, a slow mantle clock |
| The Stopped Ballroom | ground | 0x | Frank, frozen dancers, Rewind on a frozen tray. A safe haven (see ETA) |
| The Sprint Hall | ground | 2x | Sue, the Speed carousel, a fast mantle clock |
| Everything else | all | 1x | Grand Hall, lobby, mail room, upstairs, tower, street |

During the collapse these speeds change on a script (see the getaway).

## Flow at a glance

| Act | Where | Goal | Time |
|---|---|---|---|
| Ride In | Gala Street | Doodle from the bus shelter, first stall job, plant ONE escape, pick an entry | 3 to 4 min |
| Entry | Front door, or the roof via the bakery hoist | Get inside without raising the alarm | 1 to 2 min |
| Three Clocks | Slow Parlour, Stopped Ballroom, Sprint Hall | Shrink, Rewind, Speed, and read the three code digits | 4 to 5 min |
| The Rest of the Manor | Study, Mail Room, Wardrobe, Tower | Swap, Stretch, more stall jobs, the fusion pads | 3 to 4 min |
| Vault 1 | Cradles in four zones, clock in the vault | Push the vault clock to midnight with the regulator bob | 3 to 4 min |
| Vault 2 | The Hour Safe | Type the three digits, lift the Spare Minute (plus Grow and Phase on the way) | 1 min |
| Getaway | Back out | 75 s collapse while room speeds shuffle, use the plant | 1 to 1.5 min |

## Objectives

**Main:** escape with The Spare Minute. At least one hero holding it must leave the manor before 75 s.
**Side (shown on the run screen):**
- Take back all 8 powers.
- Discover a fusion (Echo Army is the new one).
- Stall Madame for 3 minutes or more in total.
- Leave nobody in the Time-Out Room.
- "Ghost": never go above alarm 0.

## New here: time zones

One rule, used everywhere: **time follows the room.**
- Guards, doors, timers, hazards, falling objects and Doodle lifetimes run at the room's speed. A Doodle ladder drawn in the Slow Parlour lasts 20 s. In the Sprint Hall it lasts 5.
- Players keep normal speed. A guard in the Slow Parlour is slow to notice you (reaction time doubles). One in the Sprint Hall is quick (it halves).
- **Props change speed when they cross a doorway.** Carry a mantle clock out of the Sprint Hall and it chimes at normal speed. Carry the pendulum bob from the Grand Hall into the Ballroom and the vault clock stops. This is the trick the whole level teaches.
- **Guards cross doorways too.** Hank slows to a crawl when he steps into the Parlour and speeds up when he leaves. Pull Frank out of the Ballroom and he thaws mid-sentence.
- Madame Minute ignores time zones. Not out of power: out of pride.
- **ETA TVs lie in the zone they live in.** The slow-room TV looks calm. The fast-room TV looks like the end of the world. The Ballroom TV is frozen on 13:00. Only the Grand Hall TV (and the tower master clock) tells the truth.

## New here: the Villain ETA clock

Madame is at the gala, and the TVs count down her trip home. **It starts at 13:00 when you leave spawn.** Chimes sound at 5:00, 2:00, 0:30 and at 0:00.

**Stall jobs** (each adds time to the true ETA, and her TVs show a confused face when it works):

| Job | Where | Adds | Quiet or loud | How |
|---|---|---|---|---|
| Traffic cones | Street | +45 s | Quiet | Carry 3 cones from the bus stop to the crossing. Her car gets rerouted |
| Dressmaker call | Gala Wardrobe | +60 s | Quiet | Phone the gala, say her hem is undone. Head picks lines. Needs the gala stamp number from the study |
| Cake order | Mail Room | +45 s | Quiet | Stamp a parcel with the study stamp, fire it down the pneumatic tube. 400 cupcakes arrive at the gala |
| Jam the master gears | Clock Tower | +120 s | **Loud**, alarm +1 | Hold all three brakes for 5 s (one per player, up to 3). Solo or duo: Echo Army holds the rest |

Total possible: +4:30, so a perfect staller gets 17:30. A team that stalls nothing gets 13:00, and a good run takes 14 to 17.

**If she arrives with the Spare Minute still inside,** Madame becomes a roaming boss. She walks in through the front door, roams toward the loudest noise, otherwise does her rounds, and cannot be hurt, blocked or slowed. She is 3 m/s with a 90 degree cone: faster than a guard, slower than a sprinting hero.
- **She won't enter a stopped-time room.** The Ballroom is her one blind spot. "It would make me late for my own entrance."
- **Alarm 2 shortens the ETA** by 90 s (never below 0:30): her phone buzzes.
- If the Spare Minute is already in your hands when she arrives, she stands at the front shutter and shouts. The collapse does the rest.

### The Monologue (one clear beat)

When Madame spots a hero, that hero is not sent to the Time-Out Room. She sits them in a velvet chair and **starts talking.** For the Monologue:
- A bar starts at **45 s** and drains in real time. While it is above 0, she keeps talking, and she ignores everyone else.
- The caught hero sees three flattery cards each round (new ones every 10 s), such as "Your watch collection is museum quality", "I could never be so punctual", "That hat suits an era".
- Madame has a **mood**: vain, punctual or nostalgic. **The caught hero cannot see it. Every ETA TV in the manor shows it.** A teammate reads the TV and calls it out: "Punctual! Say the one about being on time!"
- A line that fits her mood: **+8 s** (max 60). A wrong line: **-10 s**, and she checks her watch.
- Bar at 0: she gets bored, sends the caught heroes to the Time-Out Room, and resumes the rounds.
- The Monologue ends early if someone lifts the Spare Minute: she drops everything and runs for the shutter.
- "Insomniac" villain trait: she is immune. A run with this trait has a bigger ETA instead (see Design choices).

The comedy is the Head (or whoever's caught) trying to be sincere while a friend in another room shouts the wrong answer.

## Act by act

### 1. Ride In: Gala Street
Players spawn at the west end. The informant's tip: *"Madame's chalk box is in the bus shelter. She keeps it for the school run. Don't tell her I told you."*

- **Doodle canister** (`3`) in the bus shelter chalk box. Free. It does the early work: a ladder to the roof, a plank over the yard fence, a donut for Sid later.
- **Stall job 1:** the cones. Quick, quiet, +45 s. A good first lesson that ETA is a resource.
- **Plant ONE escape** (the second plant spot locks once one is used):
  - **Night tram** `T`: throw the points lever and wedge a cone under the brake plate (2 players, 5 s). The late tram rolls into the Tram Yard and waits there, politely, with its doors open. The yard fence is locked until the collapse.
  - **Gala balloon** `B`: ride the bakery hoist to the West Roof, then patch and fill the advertising balloon ("MADAME MINUTE PRESENTS: BEING ON TIME") with two players on the bellows (8 s). It tugs at its tether for the rest of the run.
- **Pick an entry:**
  - **Front door as the Big Guy.** The dry-cleaner's van `Y` holds an Inspector coat. 2+ players climb in.
  - **Roof.** Hoist up (one rides the counterweight, the other loads sacks), cross the West Roof, enter the Clock Tower. Quiet, but Pete lives there. If you already planted the balloon, you are on the roof anyway.

### 2. Entry: the Big Guy meets the twins
Doorman Tick (`g1`) stands at the front door checking his watch. His twin Tock (`g2`) walks the lobby and finishes his sentences from the far side.
- **Tick asks the Head: "What time is it?"** The right answer is **"Early."** "Late, sorry" fills suspicion fast. "Time to let me in" is fine.
- **Arms** shows the Inspector badge when Tick looks down at his watch (every 10 s, 3 s).
- **Hat** watches Tock's lap (about 25 s) and calls the gaps.
- **Legs** walks into the umbrella stand. Every group does this.

Suit collapse puts everyone in the lobby at alarm 1: not a failure, just louder.

### 3. The Three Clocks
Each time room is a small stealth puzzle and a power.
- **The Slow Parlour** (0.5x, `Shrink` in the music box). Hank is at half speed inside, so you can walk past him and take the canister while he yawns in slow motion. The lid is open 6 s of every 24, which is a 12 s window in slow time. The trap: Hank leaves for the hall every lap and speeds up when he does. Don't be in his doorway.
- **The Sprint Hall** (2x, `Speed` on the hour carousel). Sue runs a 14 s loop. The carousel passes the doorway every 4 s. Grab it from the doorway while Sue is at the far end, Stretch it in, or Doodle a net (the doodle lasts 5 s here, so draw fast). Taking Speed here is a bad idea, which is the joke.
- **The Stopped Ballroom** (0x, `Rewind` on a frozen waiter's tray). Frank is frozen mid-sentence. Everything frozen is safe to walk through: the champagne tower in mid-fall, the dancer in mid-twirl. Lift the Rewind canister off the tray and the champagne stays hanging. Drag Frank out through a door and he thaws, finishes his sentence, and turns around.

Each room has a **mantle clock** `m` that chimes a digit (1 to 9) every 20 clock-seconds:
- Slow room: every 40 s of yours. Just wait, count and watch Hank.
- Sprint Hall: every 10 s of yours, the chimes are a machine gun. Carry the clock into the Grand Hall and count them at normal speed.
- Ballroom: frozen mid-chime. Carry it out the door and it chimes at once.

The three digits, in the order **Slow, Still, Swift**, are the Hour Safe code. They are random per run. Nobody should carry all three clocks. It is more fun to pass numbers by shouting.

### 4. The Rest of the Manor
- **The Study** (upstairs): Snooze Sid dozes at the desk for 25 s, then does a lap. The **Swap** cuckoo `4` pops every 30 s right over his head. The gala parcel stamp is on the desk. Doodle a donut and Sid follows it.
- **The Mail Room** (ground, east): the only ground way in is through the Sprint Hall, or you come down the east stairs. The **Stretch** canister rides the sorting belt, every 12 s. The pneumatic tube is the cake-order stall job.
- **The Gala Wardrobe** (upstairs): the dressmaker phone stall job. Deja Vu Dave walks laps and reverses.
- **The Hall of Hours** (upstairs, west): the **Minute Hand** sweeps the floor every 20 clock-seconds. Jump it, Shrink under it, or Swap past it. A route to the stairs and nothing else, mostly there to be funny.
- **The Clock Tower** (roof): the master gears (the loud stall), Pete, and the Echo Army pad `*`. This is where the 3-player puzzle lives: three brakes, held for 5 s, one on each side of the shaft. Solo and duo use Echo Army (below).
- **Pocket Rocket pad** `*` in the Grand Hall: aim up the shaft and land on the tower catwalk. An entry for teams with Shrink and Stretch, and a getaway shortcut for the balloon.

### 5. Vault, step 1: the Midnight Door
The vault door `V` opens at **midnight in its own time zone**. The vault clock `C` (inside the Midnight Vault, visible only there) starts at a random time between 8:00 and 9:30 pm. It is driven by the **regulator bob**, a brass pendulum weight you carry between **cradles** `O`. The cradle in each zone sets the clock's speed:

| Cradle | Zone | Vault clock runs at |
|---|---|---|
| Parlour | slow, 0.5x | 0.5 vault-minutes per second |
| Grand Hall | normal | 1 |
| Sprint Hall | fast, 2x | 2 |
| Ballroom | stopped | 0 (parked) |

- The bob **keeps swinging while you carry it**, at the speed of the room it is in. So it drifts in transit.
- The door unlatches for good when the clock is in **11:58 to 12:02**. Past 12:02 you have overshot: use the reset lever `L` in the vault (a new random start, +30 s of regret).
- A start of 8:00 is 240 vault-minutes from midnight. At 1x that is 4 minutes. At 2x it is 2. The window is 4 vault-minutes wide: 2 real seconds in the Sprint Hall, 8 in the Parlour. So: **race in the Sprint Hall, park in the Ballroom when close, creep in the Parlour for the last stretch.**
- **Split knowledge:** the clock is in the vault. The cradles are all over the ground floor. The carrier can't see the clock. The reader can't see the cradles. They need a runner, a Hat, or a loud person in the stairwell. Nobody sees both.
- Alone, the bob is a 45% carry. With two heroes it is 60%. A Grown hero carries it at full speed (but fits through no door: the Parlour door is a normal door, enjoy).

### 6. Vault, step 2: the Hour Safe
Inside the Midnight Vault: **Grow** (`5`) and **Phase** (`6`) on pedestals, and the Hour Safe door `I` with a keypad `k`. The 3-digit code is the three mantle clock digits, in order: Slow, Still, Swift. Two wrong codes: alarm +1. At **alarm 2 (lockdown)** the digits flash on every TV, so anyone can read them. Going loud costs ETA (-90 s) and saves the clock-running.

Inside the Hour Safe: **The Spare Minute** (`$`). It is heavy (60% with 2 heroes, full speed if Grown). It stops the ETA clock the moment you lift it. The sand falls up.

Lifting it starts the collapse.

## Getaway: 75 seconds

At `t=0` a siren starts, the front shutter drops, the one-way exit door `X` unlocks and the ETA clock stops. **Room speeds change on a script**: the manor is falling apart in its own time zones.

| t (s) | What happens | What it means |
|---|---|---|
| 0 | Siren, front shutter, exit door and yard fence unlock. Madame on every TV | The tram yard is open |
| 10 | Midnight Vault floor falls into the Sprint Hall | Holes into a fast room. Falling = 6 m drop |
| 15 | **Shuffle 1:** Parlour and Ballroom go to 1x (Frank thaws, the frozen tray falls), the Sprint Hall goes to 4x | Sue becomes a blur. The elevator shortcut lands in a 4x room |
| 25 | East Landing floor splits, 4 m gap (rows 15 to 16) | Sprint jump (about 6 m), Speed, Doodle plank, Stretch, Swap, or Pocket Rocket |
| 30 | **Shuffle 2:** Grand Hall and Mezzanine drop to 0.5x, Sprint Hall settles to 1x | The ceiling falls in slow motion. Dodge it. Guards slow down too |
| 40 | Gala Wardrobe floor falls in strips. The cuckoo cuckoos twelve times | Hats everywhere |
| 50 | **Shuffle 3:** Mail Room to 2x | Its floor falls twice as fast. Sprint through it |
| 55 | **Tower stops (0x).** The great bell hangs in the air above the catwalk | Walk under it. Anything that was about to fall is waiting |
| 65 | Tower restarts at 1x, the bell lands | Don't be under it |
| 68 | Night tram whistles and leaves | Be aboard |
| 70 | Lobby chandelier drops, the Minute Hand snaps off and rolls through the wall | |
| 72 | Gala balloon cuts its tether | Be aboard |
| 75 | Manor folds in. Anyone inside is captured. Win if one hero escaped with the Spare Minute | |

**Routes** (brisk times for 2 heroes carrying):

| Escape | Route | Time | Fusion shortcut |
|---|---|---|---|
| Night tram | Hour Safe, vault, exit door, East Landing, east stairs, Mail Room, platform gate, tram yard | ~26 s | **Elevator** (Grow + Phase) at `*` in the vault sinks into the Sprint Hall and saves ~8 s, but you land in a 4x room one door from the Mail Room |
| Gala balloon | Vault, Midnight Door, mezzanine, roof stairs, tower (frozen from 55 to 65), West Roof, basket | ~38 s | **Pocket Rocket** from the Grand Hall floor up the shaft, onto the tower catwalk |
| Long way (no plant) | Vault, mezzanine, Grand Hall (0.5x from 30 s), lobby, window, street to the west end | ~58 s | None. Tight, hence the plant |

Planting is worth about 30 seconds, and that is nearly half the collapse. A team that skipped it can still win, with the stairs in slow motion.

## Guards

Eight guards, simple patrol plus vision cone (decision #10), with **time behaviours** (see Design choices). Speeds are walking pace in the room's own time.

| Id | Name | Floor | Patrol | Weak spot |
|---|---|---|---|---|
| g1 | Doorman Tick | street | Static at the front door, 70 degree sweep every 6 s. Checks his watch every 10 s | 3 s head down. Wants to hear "Early" |
| g2 | Tock | ground | Lobby loop (about 25 s). Finishes Tick's sentences | Always looks at Tick, not you |
| g3 | Hourly Hank | ground | Slow Parlour and hall. Half speed in the Parlour, normal in the hall. Waits 6 s at the west wall and 4 s at the stairs | Reaction time doubles in slow time |
| g4 | Sprinter Sue | ground | Sprint Hall loop, about 14 s of yours | Short loop, a clear gap at the far end |
| g5 | Frozen Frank | ground | Frozen in the Stopped Ballroom | Thaws when dragged out. Finishes his sentence |
| g6 | Snooze Sid | upper | Dozes 25 s (blind), alarm clock, one lap, dozes again | Can't resist a doodled donut |
| g7 | Deja Vu Dave | upper | Wardrobe loop twice, scratches head 5 s, then walks it backwards | The reversal. Know the lap count |
| g8 | Pendulum Pete | roof | Tower ring, 1.8 m/s | Hypnotised by the big pendulum: blind 3 s of every 6 |

**Alarm levels**
- **0 calm.**
- **1 suspicious:** guards +25% speed and wider cones, Tick checks everyone twice, Big Guy suspicion fills twice as fast.
- **2 lockdown:** guards chase on sight, shutters drop on the Grand Hall to lobby door and the mezzanine to wardrobe door (pass with Phase, Grow, or a Doodle door), the digits flash on every TV, and Madame's ETA drops by 90 s.

Caught heroes go to the Time-Out Room (cells) off the lobby. Any teammate opens the bars from the lobby side (2 s). Madame's captures skip this step: she starts the Monologue.

## Where each power gets its moment

| Power | Quiet use here | Loud use here | Quirk moment |
|---|---|---|---|
| Doodle | A donut for Sid. A net for the carousel | Plank over the 4 m landing gap | Doodles run on room time: 20 s in the Parlour, 5 in the Sprint Hall |
| Shrink | Crawl under the Minute Hand. Hide in the hat box | Squeeze through the yard fence bars to reach the tram early | Teammates and Hank can step on you. Voice goes squeaky when Tick asks the time |
| Stretch | Reach the carousel from the doorway | Swing the 4 m gap, grab the balloon tether | Two stretchers on one rail tangle |
| Swap | Swap past the sweeping Minute Hand | Swap with whoever is already on the tram | Keeps momentum: swap with a fast friend and arrive sprinting |
| Grow | Carry the bob and the Spare Minute at full speed | Lift the lobby window shutter | Stuck in a doorway. The bob clangs, loudly |
| Phase | Through the Time-Out Room bars | Through the lockdown shutters in the getaway | Drops the Spare Minute through the floor into the Sprint Hall (now at 4x) |
| Speed | Zip across Sue's gap | Clear the 4 m landing gap | **Can't stop:** run into the vault door, a guard, or a stack of cones |
| Rewind | Your echo replays your last 5 s: it holds a gear brake or keeps a lever pulled | Echo draws Sue's attention for a lap | **The echo trips alarms:** it replays your sprint through Tick's cone while you sit quietly in the Ballroom |

| Fusion | Moment |
|---|---|
| Echo Army (Rewind + Speed) | **New.** Three echoes at double speed for 20 s: they hold the gear brakes in the tower (stall job for solo and duo) or run decoy laps. Madame follows the nearest echo for 8 s |
| Pocket Rocket (Shrink + Stretch) | Launch up the Grand Hall shaft to the tower catwalk. Also the balloon shortcut |
| Elevator (Grow + Phase) | Vault floor to the Sprint Hall: the tram shortcut |

## Comedy beats (planned, not hoped for)
1. **Late slips.** Every item has a pink slip pinned to it in Madame's voice. The chair: *"LATE SLIP. This chair arrived four minutes early. Reprimanded."* The Spare Minute: *"LATE SLIP. I am going to be very, very on time to its funeral."* The statue of a clock: *"LATE SLIP. Still."*
2. Tick and Tock finishing each other's sentences while you stand between them.
3. "What time is it?" "Early." The only right answer in the building.
4. The Slow Parlour TV calmly showing ETA while the Sprint Hall TV looks like a stock market crash.
5. Pulling Frank out of the Ballroom: he thaws, finishes a sentence he started at 8:15 on a Tuesday in March, then sees you.
6. The regulator bob clanging on every door frame while four people whisper "shh".
7. The Minute Hand sweeping a hero off the floor like a very patient bouncer.
8. Speed's "can't stop": a hero sprints through the vault door and into the safe.
9. The echo tripping the alarm. "That wasn't me." "It is literally you."
10. The Monologue: Head says "I love how on time you are" and Madame blushes, mid-evil-speech.
11. The Hall ceiling falling in slow motion at 30 s while four heroes calmly jog out.
12. The great bell hanging frozen over the tower catwalk while a hero scoots under it with a snow globe-sized hourglass.
13. Deja Vu Dave walking the same lap backwards and not noticing.
14. Newspaper headlines that pick from the run: *"MADAME MINUTE LATE TO HER OWN HEIST. SAYS 'NEVER'"*, *"TRAM RUNS EARLY FOR FIRST TIME IN HISTORY"*, *"HOT AIR BALLOON ON TIME, FOR ONCE"*, *"400 CUPCAKES ARRIVE AT GALA, NO ONE SURPRISED"*.

## Fewer players
- **1 player:** no Big Guy (needs 2). Roof entry only. The bob is a 45% carry. The Hour Safe needs one reader and one typist, so the mantle digits stay on the clock face for 15 s after you leave. Stall jobs: the master gears need only 1 brake. Solo fusion: your **Rewind echo can high-five you**, so Echo Army needs only you. Collapse is 95 s, ETA starts at 16:00. Solo can skip Madame's mood: the Monologue shows it on the caught hero's own screen.
- **2 players:** the Big Guy works with merged roles (Legs + Arms, Head + Hat). The gear brakes need 2, with Echo Army for the rest. The vault clock needs one person at the clock and one carrying the bob, with no runner: very tight. ETA starts at 14:30.
- **3 players:** as 4, one fewer runner. ETA starts at 13:30.

## Building it (notes for the code thread)
- Geometry fits `LevelBuilder`: every room rect becomes floor + walls, 2 m cells, 6 m walls. Gray-box colours: navy walls, gold for canisters and the Spare Minute, red for the sweeper and alarm props, a different tint per time zone (blue slow, orange fast, white still).
- New systems this level needs:
  - **Time zones:** `time_scale` per room. A per-room `TimeZone` node scales `delta` for everything parented to it: guards, doors, timers, hazards, falling-prop physics, Doodle lifetime. Props switch zone on a doorway cross. Players are exempt.
  - **Speed power:** momentum-based run, no braking (release to coast about 1.5 s).
  - **Rewind power:** 5 s ring buffer of the player's transform and interact events, replayed as an echo that guards can see and that can trip alarms.
  - **Echo Army fusion:** three echoes at 2x for 20 s.
  - **Villain ETA clock:** a global countdown, stall jobs as `+seconds` events, per-TV display with per-room time scale, chime cues, an arrival event that spawns the roaming boss, and the Monologue minigame with a mood broadcast to every ETA TV.
  - **Vault clock + regulator bob:** carryable heavy prop with a per-frame drift rate from the current room's time scale, clock face, door unlatch window, reset lever.
  - **Mantle clocks:** chime a digit on a per-room cycle.
  - Also: keypad + code, carryable heavy prize, collapse script reading `collapse[]` including `time_scales`, holding cells, guard routes from `guards[].route` with `frozen`, `doze_patrol` and `patrol_reverse` behaviours.
- Rooms in the JSON carry `time_scale` where it isn't 1.0, and `run_rules` carries `eta`, `monologue` and `vault_clock`. The data keys are new but the top level is the same as level 01.
- Performance: about 230 boxes plus props, three animated props (carousel, sweeper, pendulum). Well under budget. The Minute Hand is one rotating mesh.

## Design choices to check
- **Some canisters outside the vault.** Decision #7 puts every canister in the vault. Same call as level 01: Doodle is on the street, Shrink, Rewind and Speed in the time rooms, Stretch in the mail room, Swap in the study. Only Grow and Phase are in the Midnight Vault. (Deviates from #7.)
- **8 powers and a new fusion.** Decisions #5 and #6 list six slice powers and three fusions. Speed, Rewind and Echo Army are added here, as the design doc intended for later levels. (Extends #5 and #6.)
- **Collapse is 75 s, not 90 s.** Decision #12 says 90 s for the slice. This is level 02, so the pressure goes up. Room speeds also change on a script during the collapse, which is new. (Deviates from #12.)
- **Guards with time behaviours.** Decision #10 says patrol paths and a vision cone. Here guards also have a time scale, a frozen state, a doze state and a patrol that reverses. These are still patrol paths and cones, with extra states. (Extends #10.)
- **Monologue instead of the cells for Madame's captures.** The design doc has this for villains at home, and decision #14 mentions the display jar later. The Time-Out Room still exists for guard captures. (Extends the doc.)
- **One plant only.** Decision #11 says plant ONE of two escapes, so the second plant spot locks (tram or balloon). Kept as is.
- **Lockdown makes the digits public and costs ETA.** Pillar 4: a loud team still has a path, but it lands closer to Madame.
- **Rewind echo can high-five the player (solo only).** This is an invented rule so solo players can fuse. It touches decision #8. Check whether it is too strong.
- **Madame won't enter stopped rooms.** A safe room for the team, and a fun puzzle: run to the Ballroom with her behind you. It is also a gift that may trivialise her. Check it in playtests.
- **ETA runs from spawn and starts at 13:00.** A typical run takes 14 to 17 minutes to the prize, so a team with no stall jobs meets Madame. That is intended, but it may feel harsh the first time.
- **The Insomniac trait** (immune to the Monologue) is not data yet. A run with it should give +2:00 ETA instead.
