# Level 03: Deep Sleeper

**Villain:** Leviathan. **Lair:** a harbour base built on the back of a sleeping kaiju named Gerald. Half crane-and-pipework, half creature. Leviathan is out at sea at his own regatta gala.
**Length:** 20 to 25 minutes. **Players:** 1 to 4 (tuned for 4, notes for fewer at the end).
**Data:** [`level_03_deep_sleeper.json`](level_03_deep_sleeper.json) is the source of truth for every room, door, guard, timing, trait and noise number below. The maps here are rendered from it.
**Assumes from level 02:** the Villain ETA clock, the Monologue, Speed, Rewind and the Echo Army fusion.

## The pitch for this level

Leviathan did not build a lair. He moved into a monster. Gerald is a kaiju the size of a ferry, asleep in the harbour, and Leviathan has bolted cranes, boilers and a mess hall to his back. Everything is run on one rule, written on laminated notices in Leviathan's own voice: **do not wake Gerald.**

You still have to. Not all the way, but a bit, on purpose. Noise fills a meter. As it fills, Gerald shifts in his sleep and the whole level **tilts**: crates slide, doors roll open, guards skid into walls, and you slide into things you were sneaking past. Loud is not failing, but every loud thing is also a steering wheel.

You go down: deck, into the hull, then down Gerald's throat to the vault, which is his second stomach. The treasure is a gold-dipped pearl the size of a beach ball. Lifting it wakes Gerald for good. Acid starts to rise from the bottom and you have **75 seconds** to climb out through the floors you came down, opposite to level 01, where the collapse chased you downhill.

New this level:
- **Tilt and noise.** The creature leans toward your noise.
- **The Package.** Clive, a defecting henchman, who talks, trips, and has opinions.
- **Villain traits.** Leviathan rolls one trait per run. Learn it from tells, or from the informant.
- **Last Stand.** One hero can hold a door and be captured, so next run you rescue them.
- **Gravity** (loot falls up), and the **Upside-Down Heist** fusion.

## Maps

1 character = 2 m. North is up, the harbour is south, Gerald's head is east. `y` is 0 m on the pier, 6 m on the deck, -3 m in the hull, -12 m in the gut. Only the used rows are drawn; row numbers are real.

```
== QUAY (y = 0 m) ==
    00000000001111111111222222222233333333334444
    01234567890123456789012345678901234567890123
17  ############################################
18  ####################e#######################
19  ,,,,,,,,SS,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
20  ,,,!,,,,SSg,,,,,,,,,,,i,,,,,,,,,,,,,,,,,,,,,
21  ,,,,,,,,SS,x,,,,,,b,,,,,,,x,,,,,,,s,,,,,,,Z,
22  ,,@@@@,,,,,,,,,,3,,,,,,,,,,,,,x,,,,,,,,,,,,,
23  ,,,,,,,,,,,,CZ,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,
24  wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww
25  wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwZwwwww
26  wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww
27  wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww

== DECK (y = 6 m) ==
    00000000001111111111222222222233333333334444
    01234567890123456789012345678901234567890123
 0  ############################################
 1  #,,,,,,,,,,,,#......n....#..mmmm...#,,,,,,,#
 2  #,,,,,,,,,,,,#..!.....t..#.!....8t.#,,,,g,,#
 3  #,,H,,,7,,,,,#.......1...#...g.....#,,,,,,,#
 4  #,,,,,,,,,,,,+...........+.........+,,,,,,,#
 5  #,,,,,,,,,,,,#......g....#.........#,,,,N,,#
 6  #,n,,,,,,,,,,#.SS........#.v.......#,,,,,,,#
 7  #,,,,,,,,,,,,#.SS......r.#.......s.#,,,,,,,#
 8  #,,,,,,,,,,,,#.SS........#.........#,,,,,,,#
 9  ######+############+##########+#####,,,,,,,#
10  #,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,#,,OO,,,#
11  #,,,,,,,,,,,x,,,,,,,,,,,,,,,,,,,,,,#,,OO,,,#
12  #,,g,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,#,,,,,,,#
13  #,,,x,,,,,,,,,,,,,,,,,,,,,,,,,,,,,Y+,,,,,,,#
14  #,,,,,,,,,L,,,,,,,,,,,,,,,,,,,,,,,,#,,,,,n,#
15  #,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,#,,,,,,,#
16  #,,,,,,,SS,,x,!,,,,,n,,,,,,,,,,,,,,#,,,,,H,#
17  #,,,,,,,SS,,,,,,,,,,,,,,,,,,,,,,,,,#,,,,,,,#
18  ############################################

== HULL (y = -3 m) ==
    00000000001111111111222222222233333333334444
    01234567890123456789012345678901234567890123
 0  ############################################
 1  #............#.............#.......#.......#
 2  #.l..........#....g......t.#.!...2.#.......#
 3  #..H.........#.............T..K....#...p...#
 4  #..g.........+......4......#.......#.......#
 5  #n...!.......#.............#.......#.......#
 6  #...........v#.SS..........####+#######+####
 7  #............#.SS....*.....+.g.............#
 8  #...........r#.SS..........#r.............n#
 9  ######+#############+#########+########+####
10  #........................#.........#..OO...#
11  #...g....................#.......F.#..OO...#
12  #........................#.!.......#.......#
13  #........................BY...W....+.......#
14  #.........L..............#...*.....#.....9.#
15  #...........!............#.........#.......#
16  #........................#.vV...H..#.....H.#
17  #.r......................#.........#.......#
18  ############################################

== GUT (y = -12 m) ==
    00000000001111111111222222222233333333334444
    01234567890123456789012345678901234567890123
 0  ############################################
 1  ##########################.........#########
 2  ##.......................#.........#########
 3  ##.g.....................D..5...6..#########
 4  ##.....................m.#.........#########
 5  ##....~~~~~~~~~~~~~~~....#....$....#########
 6  ##....~~~~~~~~~~~~~~~....#.!.......#########
 7  ##....~~~~~~~~~~~~~~~....#....!....#########
 8  ##....~~~~~~~~~~~~~~~....#.........#########
 9  ##....~~~~~~~~~~~~~~~.F..###################
10  ##....~~~~~~~~~~~~~~~....#.........#########
11  ##....~~~~~~~~~~~~~~~....#.........#########
12  ##....~~~~~~~~~~~~~~~....#..!......#########
13  ##....~~~~~~~~~~~~~~~....#....W....#########
14  ##.......................#.........#########
15  ##.......................+....*....#########
16  ##.......................#..V...H..#########
17  ##.......................#.........#########
18  ############################################
```

| Key | Meaning | Key | Meaning |
|---|---|---|---|
| `#` | wall / solid creature | `.` / `,` | indoor / outdoor floor |
| `w` | harbour water | `~` | acid pool (idle acid: touching it captures you) |
| `+` | door | `T` | tilt gate (opens when the level leans east) |
| `B` | flood bulkhead B2 | `D` | the pyloric door (vault, opened by feeding Gerald) |
| `S` | stairs (gangway, mess stairs) | `H` | ladder |
| `L` | cargo lift | `V` | chute (one way down) |
| `W` | winch (basket holds one cargo) | `F` | feeder chute (top, hull) / food outlet (bottom, gut) |
| `O` | blowhole shaft | `e` | gill slit (opens on inhale) |
| `@` | spawn | `b` | chowder cart with the Big Guy overall |
| `C` / `N` | plant spot: tug / crane | `Z` | escape goals: tug berth, barge, ferry steps |
| `i` | informant (Salty Sal) | `x` | trait tells (only the rolled trait's tell appears) |
| `m` | menu board (deck) / belly lights (gut) | `!` | Leviathan's notices |
| `v` | lullaby valve | `n` | noise prop (bell, gong, pipe, horn) |
| `t` | ETA TV | `s` | ETA stall job |
| `r` | stash locker (Clive waits here) | `l` | power lever P1 |
| `K` | Clive, the Package | `p` | pet spawn (Pet lover only) |
| `Y` | Last Stand wheel | `*` | fusion spot the level is tuned around |
| `1`-`9` | canisters: 1 Shrink, 2 Stretch, 3 Doodle, 4 Swap, 5 Grow, 6 Phase, 7 Speed, 8 Rewind, 9 Gravity | `$` | the Great Pearl |
| `g` | guard start (see patrols) | | |

Unmarked but important: the **ceiling trolley** that carries Swap (Rib Hall, 5 m up, rail along cols 15 to 25); the **food crates** (five, loose, in the Cargo Hold); the **Gravity canister** that is stuck to the Ballast Tank ceiling above `9`.

## Flow at a glance

| Act | Where | Goal | Time |
|---|---|---|---|
| Ride In | Harbour Quay | Doodle from the bait box, informant (one trait), plant ONE escape, pick an entry | 3 to 4 min |
| Deck | Funnel Deck, Night Mess, Bridge | Shrink, Speed, Rewind. Read the menu. Learn the tilt | 4 to 5 min |
| Hull | Boiler, Rib Hall, Dental Suite, Cargo Hold, Ballast | Free Clive, take Stretch, Swap, Gravity. Get the five foods to the chute | 8 to 10 min |
| Gut | Stomach ledge | Feed Gerald in the right order. Dee walks the ledge | 2 to 3 min |
| Vault | The Second Stomach | Grow and Phase, then lift the Pearl | 1 min |
| Getaway | Back up | 75 s collapse, acid rising, climb out | 1 to 1.5 min |

## Objectives

**Main:** escape with the Great Pearl. At least one hero holding it must leave the lair (reach a goal `Z`) before 75 s.
**Side (shown on the run screen):**
- Take back all 9 powers.
- Discover a fusion (there are three here).
- Rescue Clive.
- Name the villain's trait before you enter the gut (Villain Journal).
- "Light sleeper": never let the noise meter reach Wake.
- Leave nobody in the cells (a Last Stand hero does not count against you, but the newspaper notes it).

## Act by act

### 1. Ride In: Harbour Quay
Players spawn on the west end of the pier. The informant's tip on the run screen: *"Bait Box Benny keeps his fishing pen in there. He says he doesn't, but he does."*

- **Doodle canister** (`3`) in the bait box. Free.
- **Salty Sal** (`i`), chip stall. Tells you ONE villain trait (random, one of the six) and the snore timing. Give him a Doodled chip for a hint about the menu order's first food.
- **Plant ONE escape** (the second plant spot locks once one is used):
  - **Tug Mildred** (`C`): roll 3 drums aboard, hit the starter. Her horn plays a sea shanty at full volume and shouts Gerald a noise of +10 *before you are even inside.* She idles at the pier afterwards. Quick, but the first noise of the run is yours.
  - **Crane** (`N`): needs you to be on the deck already (step 2), so it is planted *after* entry. Quiet, 12 s, but Crane Carl naps three cells away. It lowers the hook down the blowhole and swings a cargo net out to a barge.
- **Pick an entry:**
  - **Gangway as the Big Guy.** The chowder cart `b` holds a deckhand overall. Gus waves deckhands through. 2+ players climb in.
  - **Gill slit** (`e`): the snore cycle. Every 40 s Gerald inhales and the gill opens for 6 s. Slip in, quiet, no power needed, straight into the Cargo Hold. Miss it and you get sneezed back onto the pier (+4 noise). Not for Grown heroes.
  - **Funnel Ladder:** climb the smokestack from the deck (needs the gangway first, or a Doodle ladder up the flank). Everyone leaves with a black face.
  - **Gangway, sneaking:** Gus sweeps 90 degrees every 8 s and eats a sandwich every 40 s. A 3 s window.

### 2. The Deck: learn the tilt
The deck is a strip of outdoor yard with three buildings and the blowhole at the east end. It is the tutorial for **noise and tilt**:
- **Four noise props**, one per side: ship's bell (west), dinner gong (north), court bell (east), fog horn (south). Ring one and Gerald rolls toward it for about 13 s. This is the steering wheel.
- Notice #12: *"The dinner gong is not a toy. If the gong rings, the building leans."*
- **Boris** (`g4`) is asleep in the Night Mess with Shrink in his lunchbox. Take it quietly and he stays asleep. Ring a bell first and he wakes.
- **Betty** (`g5`) guards the menu board and the Tide Clock. Rewind (`8`) sits in the clock case; her desk key opens it. Doodle a donut: she leaves the desk for 10 s and the menu is readable.
- **Dot** (`g2`) loops the yard and slides along the deck on a lean, stunned for 3 s when she hits a wall. **Carl** (`g3`) dozes by the crane.
- **Speed** (`7`) sits in the lifeboat on the Funnel Deck. Cut the tarp straps. The lifeboat is a loose object: a lean east slides it out of the way, loudly.
- **ETA TVs** show Leviathan's yacht position, his selfies from the gala, and the clock (22:00 start). Two stall jobs (`s`, each +2:00): tie the yacht's mooring ropes in a bow (pier), or send his yacht to the wrong harbour (Bridge radio).

### 3. The Hull: Clive, the foods, and three more powers
Take the **mess stairs**, the **funnel ladder**, or the **cargo lift** (pull lever P1 in the boiler first, noise +4). The hull is a ribcage with machinery bolted in. **Hush Harriet** (`g6`) is a Listener (new guard type): she cannot see, she hears. Sneaking is silent; walking is 4 m; Grown footsteps carry 20 m. A Grown hero in the Rib Hall is a bad idea.

**Swap** (`4`) is on a ceiling trolley 5 m up in the Rib Hall. Rest position is mid-rail, out of reach. Steer Gerald WEST (the boiler pipe is the quiet way, the funnel bell the loud way) and the trolley rolls to the west girder, where Stretch, a Doodle ladder, or Pocket Rocket gets it. Lean east and it rolls back out of reach, so grab fast.

**The Dental Suite** holds **Clive** and **Stretch** (`2`, a dentist's floss reel). The suite door is a **tilt gate**: it opens on an east lean and closes when Gerald levels out. Wedge it with a loose crate or a Doodle block, or Phase, Grow, or Doodle a door. Steering east takes noise (bell, pipe), so you spend stealth to save Clive.

**Gravity** (`9`) is stuck to the ceiling of the Ballast Tank. *Somebody's loot fell up.* Reach with Stretch, a Doodle ladder, or Pocket Rocket.

**The foods.** Five crates (fish, tyre, cake, anchor, barrel) lie in the slick Cargo Hold. They slide when Gerald leans. The menu board says which three, in what order (random per run). You put them down the **feeder chute** (`F`, in the throat) one at a time. Feeding is how you open the vault, so a hero at the bottom watches the belly lights and shouts.

**Hank** (`g8`) loops the hold and slides on crates. **Bob** (`g7`) checks the boiler valve. **Keith** (`g9`) walks the Feed Gallery and the kennel door. The **throat** has the ladder, the chute, the winch and the feeder.

### 4. The Gut: feed Gerald
Climb or slide down the throat into the Gullet Landing. A door leads onto the **Stomach ledge**, a ring walkway around a lake of acid. **Diver Dee** (`g10`) walks it in a diving helmet; she is a Listener too, and her helmet muffles her ears.

The belly lights (`m`) blink once per correct food in order. A wrong food gives a hiccup: noise +25, the order resets, the food is spat back. Right order, the pyloric door `D` opens, Gerald swallows, and the Second Stomach opens.

Quiet cross: Gravity bubble or a Stretch grab along the ceiling ribs over the pool, silent past Dee.

### 5. The Vault: Gerald's second stomach
Pedestals with **Grow** (`5`) and **Phase** (`6`), and the **Great Pearl** (`$`). Notice #44: *"I put the treasure in Gerald's stomach so it would be safe. Gerald does not know."* Notice #45: *"Do not lift the Pearl."*

The Pearl is heavy: 2 normal heroes carry it at 60% speed, or 1 Grown hero at full speed. It cannot be carried up a ladder by a non-Grown hero (two hands), and a Grown hero is too wide for the throat tube. In the getaway it goes up the **winch**, or by Gravity, or by Upside-Down Heist.

Lifting the Pearl starts the collapse. The vault door will not reopen.

## The tilt (noise and Gerald)

**Noise** is a meter, 0 to 100, shown as a heartbeat on the HUD. Quiet actions add 0. Everything loud adds a number (full table in the JSON `noise` block):

| Action | Noise |
|---|---|
| Sneak, walk, Doodle, Shrink, Phase | 0 |
| Sprint | +1 per second |
| Grown footstep | +3 each |
| Door slam, Stretch snap | +2 / +3 |
| Crate lands | +4 |
| Smash glass | +8 |
| Bell, gong, horn | +12 |
| Pipe bang | +8 |
| Guard shouts | +5 |
| Alarm 1 / Alarm 2 | +10 / +20 |
| Cargo lift ride, tug start | +10 |
| Wrong food | +25 |
| Clive trips on a lean | +6 |

Noise decays 1 per second after 3 s of quiet. Lullaby valves (`v`, three in the lair) drop it by 25 once each (hold 4 s, then it jams for 90 s).

**Tiers:**
- **Calm (0 to 34):** snore cycle only. Gerald inhales (lean west 2 degrees, the gill opens) and exhales (lean east 2 degrees, a gust up the blowhole) every 40 s.
- **Stir (35 to 64):** creaks. Barrels and carts drift. Sleepers wake (Boris).
- **Shift (65 to 99):** 8 degree leans for about 13 s each. Crates slide, tilt gates move, standing still on slick floors (Hold, Rib Hall) drifts you, running uphill is 25% slower.
- **Wake (100):** 18 degree rolls, a roar, guards run to the loudest spot, alarm +1. Noise drops to 60 and it can happen again.

**Direction rule:** Gerald rolls toward the loudest noise of the last 10 s, so that side of the level goes DOWN. Ring the east bell and the east end drops. Everything slides east. This is the whole toy.

**What you do with it:**
- Open the Dental tilt gate (east).
- Bring the Swap trolley to the west girder (west).
- Slide the food crates toward the throat door (east).
- Slide a guard into a wall (stun 3 s) or into the acid pool.
- Roll a cart onto a pressure plate, a crate across a laser, a lifeboat out of the way.
- Slide *yourself* downhill on purpose: it is a free shortcut across the deck.

**A Gravity bubble ignores the tilt.** Standing in one on a lean is like standing in a calm room. Doodled objects slide too (they are real).

## Villain traits

Leviathan rolls ONE trait per run. The informant tells you one (random). The tell for each is a prop on the pier or the yard. Everything else is found by looking. Journal entries are logged as you spot them.

| Trait | Tell (where) | In-level effect |
|---|---|---|
| **Paranoid** | A camera watching a camera (pier by the gangway), taped sign "WHO WATCHES THE WATCHERS? ME." | 8 camera domes on the deck, mess corridor and Feed Gallery (90 degree cone, alarm +1 on sight, 2 s pause at each end of their sweep). Doors re-lock 15 s after you open them. Doodle a hat on a camera. |
| **Night owl** | Energy drink mountain, clock stuck at 3:00 (deck yard) | ETA starts 3:00 shorter (19:00). Day-shift guards (Boris, Hank, Keith) are asleep and stay asleep until noise 65. Awake guards have -20% vision cones. |
| **Show-off** | A 4 m banner of his face and a confetti cannon (pier) | Spotlights sweep the yard and court (3 s sweep, alarm +1 if caught). Canister power hum range doubled. Opening the pyloric door plays a fanfare (+15 noise). Lifting the Pearl sets off fireworks: noise +20 at collapse start. |
| **Pet lover** | Claw scratches and a bowl labelled BISCUIT (pier) | Biscuit the hermit crab roams the hull and stomach ledge. He smells Clive, so Clive must be stashed. Touching you = alarm +1. A Doodled fish or dropped sandwich keeps him busy for 12 s. Guards ignore you for 2 s if a crab is next to them. |
| **Vain** | A mirror bolted to the rail, a gold comb on a chain, three portraits of the same man (deck yard) | Guards stop 3 s at each of 9 mirrors. Mirrors let a guard see one extra corner. Monologue flattery lasts twice as long. |
| **Insomniac** | A sheep tally wall counted to 11,402, a kettle that is always warm (deck yard) | Immune to the Monologue (caught = captured fast). He keeps Gerald heavily sedated: noise tiers +15, valves do -50. He squeaks back and forth on the TVs 5 s before ETA zero. |

Rule of thumb: every trait has a *benefit* and a *cost*, so no trait is "the bad roll".

## The Package: Clive Mudge

**Assistant Tooth Brusher to Gerald (4,000 teeth).** Anxious, chatty, loyal to Gerald, big on procedure. He defected after being made to brush Gerald's back teeth without a safety line. Wears a high-vis vest. Calls everyone "colleague". Notice #31 says: *"Clive is NOT being held. Clive is resting his teeth."*

**Rescue:** open the Dental Suite door and cut his strap (2 s). Then:
- He follows at 2 m/s (heroes walk about 4). He talks. Every 10 s he adds noise +1. On a lean of 8 degrees or more he trips: noise +6.
- **Stash him** in a locker `r` (he waits and complains) to keep him quiet, or keep him with you.
- **Carry him:** one hand, you move at 80% and cannot sprint.
- He will not jump from 3 m or higher, will not touch acid, and will not go first.
- He climbs ladders slowly (20 s vs 10 s) and only with a hero right behind him.

**Opinions** (examples): "This is not the proper procedure." "Five safety breaches in that one corridor." "I'm not saying you're wrong, I'm saying a form exists." "I want it noted that I said left."

**Sometimes he helps:**
- On rescue, he tells you the trait if you have not found it.
- He mutters the first food on the menu. *"Always starts with fish. Always."*
- Asked at a lullaby valve, he turns it himself with no jam (he loves Gerald): noise -25.
- On the ladder, he shouts which rung is loose.
- In the winch basket, he counts cranks aloud, so the winch takes 5 s instead of 6.

**The greed choice.** The winch basket holds ONE cargo: the Pearl OR Clive. Carrying Clive also leaves you a hand short. *"Drop the gold or leave the henchman?"* Clive left behind is captured. Both is possible with Gravity or Upside-Down Heist. Reward: he joins your HQ roster.

## Last Stand

One hero can hold a door and be captured, which unlocks next run's rescue of that hero.

| Point | Where | What the holder does | Effect |
|---|---|---|---|
| **LS1** | B2 bulkhead `B`, wheel `Y` on the throat side | Hold the wheel for 20 s (not before t=15) | Keeps acid out of the Cargo Hold and cargo lift for 20 s more. The holder is swept into the gut. |
| **LS2** | Yard to court door `+`, wheel `Y` on the yard side | Hold 25 s (not before t=10) | Blocks the Relief Squad (3 guards from the bridge) so the crane route stays clear. |

The holder is captured when the door gives. The run is still a win if another hero gets the Pearl out. The next run offers a rescue mission for that hero as the Package. **Echo Army** can send your echo to hold instead: 10 s, no capture, no unlock. Safe, but you did not do the brave thing.

## Getaway: 75 seconds

At `t=0` the Pearl comes up, Gerald wakes (roar, noise locked at 100 for 6 s), sirens start, and **acid starts rising from the gut**. Floors flood from the bottom up, so you climb the way you came down. If a Relief Squad is out, it leaves the bridge too.

| t (s) | What happens | What it means |
|---|---|---|
| 0 | Wake. Sirens. Acid starts at -16 m | The vault door will not reopen |
| 2 | Lean EAST 12 deg, 8 s | Slides you (and the Pearl) toward the gullet door |
| 10 | Acid on the stomach ledge (ankle) | Ledge ring slows you 30% |
| 14 | Lean NORTH 14 deg, 8 s | Uphill to the gullet door, sliding loot goes the wrong way |
| 20 | Lullaby valves die, lights flicker | Noise stays at 100 now |
| 25 | Acid 6 m up the gullet | Ladder base and chute are underwater. Be above the line |
| 30 | Power fails. Lean WEST 16 deg, 6 s | Cargo lift dies |
| 40 | Acid wets the hull (throat, feed gallery, ballast) | Ankle deep |
| 50 | Rib Hall and Hold waist deep. Lean SOUTH 18 deg | LS1 holds the Hold 20 s longer. The deck points at the harbour |
| 60 | Hull full. Yard cargo slides into the sea. Crane swings | Last chance for the mess stairs |
| 68 | Gangway bends toward the water. Tug horn jams on | Sprint the last stretch |
| 75 | Acid on the deck. Lair folds in | Anyone inside is captured. Win if one hero got the Pearl out |

Acid depth: under 0.5 m is a slow (-30%); 0.5 to 1.5 m is -60% and you dissolve in 3 s (captured); deeper is captured at once. Grown wades at half depth. Shrunk dissolves at double.

**Routes** (brisk times for 3 to 4 heroes carrying):

| Escape | Route | Time | Fusion shortcut |
|---|---|---|---|
| Tug (planted) | Vault, stomach ledge, gullet, ladder or winch, throat, hold, cargo lift, yard, gangway, pier | ~55 s | **Upside-Down Heist** (Swap + Gravity) at `*` in the gullet lifts team, Pearl and Clive up the throat in 3 s: ~41 s. |
| Crane (planted) | Vault, ledge, gullet, ladder or winch, throat, ballast, blowhole hook, court, net to the barge | ~50 s | A Gravity hero floats up the blowhole with the Pearl in 3 s: ~36 s. |
| Long way (no plant) | Vault, ledge, gullet, winch, throat, hold, rib hall, mess stairs, yard, gangway, pier, ferry steps | ~72 s | None. Hard, but possible, which is the point of planting. 3 s of slack. |

The tug route needs the lift working (lever P1, pulled on the way in) or you take the mess stairs and lose about 12 s. Planting is worth 15 to 30 s. If the ETA has hit zero, Leviathan's yacht is in the tug berth and the tug route is gone: crane or long way only.

## Guards

Ten guards: nine **watchers** (vision cone, decision #10) and two **Listeners** (a new type that hears). Speeds are walking pace, cells as on the map.

| Id | Name | Floor | Type | Patrol | Weak spot |
|---|---|---|---|---|---|
| g1 | Gangway Gus | pier | Watcher | Static at the foot of the gangway, sweeps 90 degrees every 8 s | Sandwich every 40 s (3 s head down) |
| g2 | Deckhand Dot | deck | Watcher | Loops the Dorsal Yard | Slides on leans, stunned on walls |
| g3 | Crane Carl | deck | Watcher | Static in the crane cab at the court | Dozes 8 s every 30 s |
| g4 | Bunk Boris | deck | Watcher | Asleep in the Night Mess | Wakes at noise 35 (65 with Night owl) |
| g5 | Bridge Betty | deck | Watcher | Desk 15 s, then a lap past the radio | Cannot resist a donut. Holds the Tide Clock key |
| g6 | Hush Harriet | hull | **Listener** | Rib Hall loop, stops 3 s at the corner | Hears, does not see. Sneak past, never sprint |
| g7 | Boiler Bob | hull | Watcher | Loops the boiler gallery, checks the valve | Predictable 5 s wait at the valve |
| g8 | Hold Hank | hull | Watcher | Loops the Cargo Hold | Slides on crates |
| g9 | Kennel Keith | hull | Watcher | Feed Gallery, back and forth | Pet lover: whistles for Biscuit for 4 s at the east end |
| g10 | Diver Dee | gut | **Listener** | Stomach ledge ring, 4 s wait at the north-east corner | Muffled helmet, short hearing. Immune to acid |

**Listener hearing** (Harriet / Dee): sneak 1.5 m / 1 m, walk 4 m / 2.5 m, sprint 9 m / 6 m, Grown step 20 m / 14 m, power use 6 m / 4 m. Walls do not block sound.

**Alarm levels** (separate from the noise meter; Wake adds +1)
- **0 calm.**
- **1 suspicious:** guards +25% speed, wider cones, Listener hearing +30%.
- **2 lockdown:** guards chase on sight, shutters drop on the mess door, the Rib-Hold door and the yard-court door (pass with Phase, Grow, or a Doodle door), and the menu shows on every ETA TV.

Caught heroes go to the holding cell in the Kennel. Any teammate opens the bars (2 s).

## Where each power gets its moment

| Power | Quiet use here | Loud use here | Quirk moment |
|---|---|---|---|
| Doodle | Fish bait for Biscuit or the feeder; a donut for Betty; a ladder to the Swap trolley | Doodle a door through the lockdown shutter | Doodled crates slide on leans too |
| Shrink | Gill squeeze, steam ride up the blowhole, steal Boris's lunchbox | Shrunk hero rides a gust up the shaft | Teammates (and Biscuit) can step on you |
| Stretch | Grab Swap from the west girder, reach the Gravity ceiling | Swing across the acid pool in the getaway | Two stretchers on one rail tangle |
| Swap | Bring a teammate across the stomach ledge | Swap with the one nearest the ladder in the getaway | Keeps momentum: slide down a lean and arrive sliding into Dee |
| Grow | Hold the Dental gate open with your body; carry the Pearl alone | Stomp to steer the tilt on purpose (+3 per step) | Does not fit the throat ladder. Harriet hears every step |
| Phase | Walk through the Dental gate or a lockdown shutter | Walk the wall of the vault into the stomach ledge | Drops what you hold: the Pearl falls through the floor, and in this lair that is DOWN toward the acid |
| Speed | Beat Dee's turn on the ledge; run the tilt gate's window | Sprint-carry the Pearl across the ledge at 80% | Can't stop: sprint straight into a wall (noise +10) or the pool |
| Rewind | Undo a wrong food (within 4 s: no hiccup); un-slide a crate | Rewind yourself 5 s up the ladder as the acid arrives | Your echo walks your old path in front of a guard and sets off an alarm |
| Gravity | Walk a ceiling rib over the pool, past Dee; lift Clive up the throat | Launch guards upward (stunned, +8 noise) | Loot falls up: the Pearl floats to the ceiling the moment you let go |

| Fusion | Moment |
|---|---|
| Pocket Rocket (Shrink + Stretch) | Fire a Shrunk hero at the trolley rail for Swap, or across the stomach pool in the getaway. Reused from level 01 |
| Echo Army (Rewind + Speed) | Echoes crank the winch for you, or hold a Last Stand wheel for 10 s (no capture). Reused from level 02 |
| Upside-Down Heist (Swap + Gravity) | New. Flip a 6 m bubble for 12 s: everything inside falls up to the ceiling, including you. In the gullet it rides the whole team, Pearl and Clive up the throat in 3 s. Also: flip Harriet's hall and send three guards to the ceiling holding their coffee |

Also works: Elevator (Grow + Phase) sinks you from the deck to the hull in one go (quiet, but Grown footsteps still ring in the Rib Hall). Big Door lets you skip the Dental gate quietly.

## Comedy beats (planned, not hoped for)
1. The **notices**. Leviathan's laminated signs, numbered, getting more passive-aggressive. *"Please do not clap."*
2. Being inhaled by the gill and spat back onto the pier.
3. Clive's safety briefing, whispered loudly, during a stealth pass.
4. Ringing the gong and the whole level sliding into the bunk room.
5. Boris's bunk bed rolling across the Mess with Boris still asleep in it.
6. Harriet shushing a Grown hero's footsteps. The Grown hero tiptoes. (A very large tiptoe.)
7. Feeding Gerald a tyre by mistake: a hiccup that throws the heroes up the wall.
8. The Pearl floating gently to the ceiling the moment a hero lets go. Clive hugs it.
9. Dee sliding past on her helmet into the acid pool, unharmed, suit bobbing.
10. Upside-Down Heist: three guards on the ceiling, still holding their coffee.
11. Clive: "That's the bravest thing I have ever seen. Please run." (Last Stand.)
12. The tug horn jamming on during the final stretch, playing a shanty over the collapse.
13. Leviathan's postcards on the TVs from the regatta: selfies, thumbs up, getting closer.
14. Newspaper headlines that pick from the run: *"LOCAL KAIJU WAKES, DENIES EVERYTHING"*, *"HENCHMAN DEFECTS; NOTES FIVE SAFETY BREACHES"*, *"TREASURE FOUND IN GERALD"*, *"CRANE OPERATOR FOUND HANGING FROM OWN CRANE"*.

**Running gag: Notice #n.** Leviathan's voice, numbered, on laminated cards stuck to anything (full text in the JSON). The final one, #51, is on the gullet wall: *"Rising acid is normal. It is called digestion. It happens to all of us."*

## Fewer players
- **1 player:** no Big Guy (needs 2). Take the gill. Clive is optional; if freed he rides in the winch basket. The winch auto-cranks in 14 s. The menu board stays readable for 20 s after you leave. Last Stand is not available (no one to rescue), use an Echo. Collapse is 95 s.
- **2 players:** the Big Guy works with merged roles. Last Stand costs half the crew, so Echo Army is the realistic version. The winch takes both players. Collapse is 85 s.
- **3 players:** as 4, one fewer carrier. Collapse is 80 s.

## Building it (notes for the code thread)
- Geometry fits `LevelBuilder`: every room rect becomes floor + walls, 2 m cells, 6 m walls. Floors are `quay` 0, `deck` 6, `hull` -3, `gut` -12. Gray-box colours: navy walls, gold for canisters and the Pearl, red for acid, a sickly green for Gerald's flesh.
- **Tilt:** one `TiltSystem` holds the noise meter and a gravity vector. Do not rotate geometry. Rotate the project gravity direction, apply a camera roll, and give loose props (`loose_objects`) a slope slide. Heroes on slick floors (`surface: "slick"`) get a drift. Tilt gates read the current state. Noise events are `{amount, position}` so direction is derived.
- **Acid:** a rising plane with a depth-based speed modifier, per-floor y from `acid.level_y`. Cheap: one big transparent mesh moved by the collapse script, plus Area3D depth checks.
- **Package carry:** an NPC that follows, can be carried (one hand slot), stashed, trips on lean, has a bark table (`package.opinions`) and conditional help events. New carry slot shared with heavy prizes.
- **Winch:** a cargo slot of 1 (Pearl or Package), two crank interactables, timing from `connections.winch`.
- **Traits:** a `TraitRoll` at run start picks one from `run_rules.trait_pool`. Level data lists each trait's `effects` and its `tell` marker (`trait_tell`), which only spawns if that trait is active. The informant reveals one. Villain Journal logs found tells.
- **Gravity:** a bubble volume that overrides the gravity vector, ignores tilt, and tags carried loot with "falls up". Upside-Down Heist is that volume at 6 m radius for 12 s with the fusers anchored on the ceiling.
- **Listener guards:** a `hear_m` table by movement state instead of a vision cone.
- **Last Stand:** an interact-hold door with a timer, then a capture flag saved to the meta layer as "next run's rescue".
- **Feeding puzzle:** an ordered list of 3 foods; chute outputs to the stomach ledge, belly lights report progress.
- Performance: about 380 boxes plus props, plus one acid mesh and the creature skin mesh. Under budget.

## Design choices to check
- **Canisters outside the vault, again.** Decision #7 puts every canister in the vault. Here 7 of 9 are scattered and only Grow and Phase wait in the vault, for the same reason as level 01.
- **Nine powers, not six.** Decision #5 says six slice powers. Speed and Rewind come from level 02; Gravity is new here. Fusion count also goes up: Upside-Down Heist is the new one, plus two reused (decision #6 only names three).
- **Collapse is 75 s, not 90 s.** Decision #12 says 90 s. Shorter, because acid is faster than a falling floor. It is tuned with more floors to climb.
- **Escape plants changed.** Decision #11 names a zipline or getaway car. This lair is a harbour, so the plants are a tug and a crane. The one-plant-only rule is kept.
- **No code puzzle.** Level 01's code is replaced by an ordered feeding menu. It is still split information (menu on the deck, feeder in the hull).
- **New guard type (Listeners).** Decision #10 says patrol paths and a vision cone. Listeners hear instead of seeing. If that is too much for the slice, make Harriet and Dee watchers.
- **The Package rescue and Last Stand are introduced here**, though the master design lists rescue missions for later and the slice defers them.
- **A second meter.** Noise sits beside alarm. If that is too much to read on the HUD, merge it with alarm and tilt on alarm tiers.
- **Gravity and tilt are real physics risks.** Tilting is faked by gravity vector and camera roll only. If sliding feels bad, the fallback is "tilt only moves tagged loose objects and guards".
- **Length.** 20 to 25 min is longer than level 01's 12 to 18 min. Intended for the escalation, but check if the middle drags.
