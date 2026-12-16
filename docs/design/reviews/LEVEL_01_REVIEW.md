# Level 01 "Opening Night": playtest and critique

Scope: Level 01 only. Sources: `/tmp/digest_L0_L1.md` (sections L1.1 to L1.9, Section 0, Discrepancy Register) and `/tmp/digest_systems_key.md`. I did not play the build and did not read the code. This is a paper walkthrough from verified numbers.

How to read the tags:

- **[V]** verified fact, copied from a digest. The section is cited, e.g. (L1.3), (SYS) for the systems key, (DR 17) for Discrepancy Register row 17.
- **[I]** inferred by me from verified numbers. The arithmetic is shown. Needs a hand check in the build.
- **[J]** my judgement as a designer. Not a fact.

Owners: **MAIN** = core code thread. **ART** = thread "Make level 1 museum look stunning". **GPT** = asset or second-opinion task. Rendering, HUD style, movement feel and the onboarding concept belong to other threads. Where a finding touches them I give only the Level 1 hand-off.

Coordinates are world metres (x east, z south). Ground floor y=0, upper floor y=6, roof y=12 (L1.1).

---

## (a) Verdict in ten lines

1. The bones are good. The museum has a real heist shape: case the street, pick a way in, get a code, crack a vault, carry something heavy out while the building falls.
2. The player is not told that shape. The gold arrow says "Find a way inside" and points at the one door with a guard standing in it.
3. One catch flips the whole level to lockdown, and the alarm never goes back to zero after that. For a first level this is far too harsh.
4. Once a guard chases you he is faster than your sprint. Running, the first thing anyone tries, cannot work.
5. The "held Shift, nothing happened" problem is here three times: in the Big Guy suit, while carrying the prize, and while crouched. None of them says why.
6. The first choice in the level, where to plant the getaway, is one instant key press with no weight, and the bot data says it saves about 1.5 seconds.
7. The key item (the keycard) sits 2 m in front of a guard, and the quiet tools to get past her are locked behind the keycard. The intended answer, the Big Guy suit, is never pointed out.
8. The best ideas are hidden: the reader and typist see-saw around Monitor Mo, and the Big Door fusion that opens the vault straight onto the zipline terrace.
9. The getaway is the strongest beat on paper, but 48 seconds with a solo carrier at 3 m/s leaves 12 seconds with no guards at all.
10. Fix the first five minutes, make failure soft and readable, and signpost the two hidden gems. Then this is a baseline worth copying.

---

## (b) Route walkthrough as a first-time player

Each spot: what they see, think, do, feel. Flags: **LOST**, **BORED**, **UNFAIR**, **GOOD**.

### Spot 1. Gala Street spawn (x 5 to 11, z 53)

- See: a night street 80 m long and 16 m deep [V] (L1.1). A 15 s cold open, three panels [V] (SYS). Objective "Plant your getaway" with an arrow to the nearest plant spot [V] (L1.2, L1.7).
- Think: "Plant what? What is a getaway?" The nearest spot is the car at (9, 43), about 10 m from spawn. The zipline spot is at (75, 37) on the upper terrace [V] (L1.2). The arrow picks the nearest [V] (L1.7), so from spawn it always picks the car [I].
- Do: walk 10 m, press E once. It is instant, no hold [V] (L1.2 item 2, DR 19). Prompt: "Reserve the getaway car" [V].
- Feel: nothing. The biggest strategic choice in the level took two seconds and they did not know it was a choice. **BORED**, and the zipline option is invisible. [J]

### Spot 2. The street, heading east (x 11 to 60)

- See: objective changes to "Find a way inside", arrow on the front door at (67, 39) [V] (L1.2). That is about 59 m east of spawn [I].
- On the way they pass, with no objective line for any of them [V] (L1.2 objective list): the Doodle canister in the news box at (25, 53); the dock shutter at (13, 39) and dock vent at (21, 39), both behind them by now; the Big Guy suit at the van at (41, 47); the fire escape at (57, 41) with a bottom rung 3 m up.
- Think: "Follow the arrow." Most will sprint. If they have not sprinted for 14 s a chip says "HOLD TO SPRINT" [V] (L1.6).
- Do: many will run straight past the Doodle canister. It is about 4 m off the direct line and nothing marks it [I from coordinates; glow on canisters is not verified, L1.7].
- Feel: fine, slightly empty. A 59 m run with no event. **BORED** for the back half. [J]

### Spot 3. Doorman Dale (67, 41)

- See: a guard standing in front of the door the arrow points at. He faces south toward the street, sweeps 70 degrees over 6 s, sees 14 m in a 100 degree cone [V] (L1.3). No cone is drawn in the world [V] (SYS).
- Think: "The arrow says go here." They walk in.
- What happens: at close range he fills suspicion in about 0.8 s, then a 0.6 s "!" beat, then a chase [V] (L1.3). His promised sneeze (a 2 s blind window every 30 s) is not wired [V] (L1.3, DR 17). The front door itself is simply open [V] (L1.1). No "doorman checks" logic exists [V] (L1.3).
- The chase: spotting raises alarm to 1, and alarm 1 gives guards x1.25 speed, so he chases at 8.25 m/s against a hero sprint of 8.0 [V numbers, I conclusion] (L1.3, SYS). He catches at 1.3 m.
- Result: a catch sets alarm 2, lockdown [V] (L1.3). Shutters drop on two inner doors, the vault code rotates, every guard chases on sight, and the alarm floor is 1 for the rest of the run [V] (L1.3).
- Feel: "I did what the game told me and got punished in the first 90 seconds." **UNFAIR**. This is the most damaging moment in the level. [J]

### Spot 4. The Big Guy suit at the van (41, 47)

- See: a suit by a van. Up to four heroes climb in: Legs walks, Hat sees and pings, Arms interacts, Head answers [V] (L1.5). A solo hero can board too [V] (L1.2 item 3, DR 21).
- Think: if they find it, "this is clearly the disguise for the doorman". This is the right read and the best fantasy in the level. [J]
- Do: board, walk to the door at suit speed 5.0. The suit has no sprint at all [V] (L1.8). Holding Shift does nothing and nothing says so [V] (SYS).
- Feel: the comedy lands in a group. The owner's exact complaint (Shift, nothing) repeats here inside the first two minutes. **GOOD** idea, **LOST** on the input. [J]
- Unknown: the digest lists no hint chip for the suit (L1.6) and does not say what prompt the suit shows. Hand check.

### Spot 5. Other ways in: dock and roof

- Dock shutter (13, 39): opened by lever L2, which is at (5, 35) inside the Loading Dock [V] (L1.1). So the lever is on the far side of the shutter it opens [I from coordinates]. Grow also lifts it (not verified) but Grow is in the vault [V] (L1.2).
- Dock vent (21, 39): Shrink only [V]. Shrink is in a gallery case inside the building [V] (L1.2 item 5).
- Fire escape (57, 41): needs a Doodle ladder, Stretch, or standing on a teammate. Not verified in code [V] (L1.1).
- Think: "Three ways in" in the design. For a first-time crew with only Doodle available on the street, the working ways in are the suit through the front door, or Doodle [I]. Doodle draws a 1 x 2 m door for 10 s, or a ladder if aiming up [V] (SYS). Whether a Doodle door works on the outer wall is not stated in the digests. Hand check.
- Feel: a player who tries the dock first finds a shutter and a vent they cannot open and no explanation. **LOST**. [J]

### Spot 6. Lobby (x 54 to 78, z 12 to 38)

- See: Desk Darlene, static at (63, 19) facing south. The keycard is on the desk at (63, 21) [V] (L1.2, L1.3). The turnstile is at (65, 27) and needs the card [V] (L1.1). Gary starts at (61, 33) and patrols out through the lobby door at (53, 21) [V] (L1.3).
- Think: "I need that card. She is looking right at it."
- Fact: the card is 2 m in front of her [I: z 21 minus z 19]. Guards notice at any angle inside 2.0 m and she is facing it anyway [V] (L1.3). The suit's Arms reach 4.5 m [V] (L1.5). So the suit is the intended grab [I].
- Unknown: the front door is at z 39 and the turnstile at z 27, between the door and the desk at z 21 [I]. The digests do not say whether the turnstile line spans the lobby. If it does, the card that opens the turnstile is behind the turnstile for anyone entering by the front door. Hand check; this could be a hard block or a non-issue.
- Feel: in the suit, with four people arguing about who presses what, this is the funniest beat in the level. **GOOD**. Out of the suit it reads as impossible. [J]

### Spot 7. Hall of Borrowed Glory, the gallery (x 2 to 26, z 2 to 24)

- See: two display cases, Shrink at (9, 7) and Stretch at (19, 7). Card reader K1 at (15, 3). Brass plaques with jokes [V] (L1.2, L1.7).
- Cases open by card reader K1, by lever L1 upstairs at (21, 3) in the Security Office, or by smashing (alarm +1) [V] (L1.2 item 5).
- Gary walks in through the door at (27, 13), crosses to (13, 13), then stops 4 s at (13, 21). His full cycle is about 63.5 s [V route, I timing] (L1.3). The design doc says 45 s (DR 25).
- Think: "Take back a power." With the card this is a clean, readable beat: wait for Gary, swipe, grab.
- Hint chips fire on first hold: "SHRINK: SQUEEZE INTO VENTS", "STRETCH: HOLD, AIM, LET GO" [V] (L1.6).
- Feel: **GOOD**. This is the first room that plays like a stealth game. Without the card the only option on this floor is to smash, which costs an alarm level. [J]

### Spot 8. "Find the vault code", and the arrow that points through the ceiling

- See: objective "Find the vault code", arrow to the monitors at x 7 to 13, z 3 in the Security Office [V] (L1.2 item 7).
- Fact: the Security Office (x 2 to 26, z 2 to 18, upper floor) sits directly above the gallery (x 2 to 26, z 2 to 24, ground) [V] (L1.1). The waypoint is an arrow plus a distance [V] (L1.7).
- Think: standing in the gallery, the arrow says the goal is a few metres away. It is 6 m straight up. They circle the room looking for a monitor. **LOST**. This is the "felt lost" complaint, relocated to Level 1. [J]
- Ways up: the back stair in the gallery's south-west corner (x 2 to 6, z 18 to 24) whose top door is a staff door needing the keycard or Phase; or the atrium stairs (x 49 to 52, z 31 to 38), across the mezzanine, into the Laser Hall, and west through the lasers [V] (L1.1).

### Spot 9. Atrium of Me (x 28 to 52, z 2 to 38)

- See: a statue 10.5 m tall on a footprint of x 36 to 44, z 20 to 28. The Swap canister is in its crown [V] (L1.1, L1.2 item 6).
- This is a proper landmark, visible from most of the building. **GOOD**. [J]
- Shelly loops the room in about 48.5 s and stops 3 s at (49, 29), which is 2 m north of the foot of the only public staircase [V route, I timing and distance] (L1.3). Design says she should stop at the statue (DR 18).
- Mezz Morris loops the mezzanine ring above in 38 s with no stops, passing the stair head at (49, 35) [V route, I timing] (L1.3).
- Think: "The stairs are right there but someone is always looking at them." Two guards cover one staircase from both ends. A beginner cannot read two overlapping timers with no cones drawn. **UNFAIR** for a first level. [J]
- The Swap crown: reachable only with feet at y 5 or higher, within 9 m [V] (L1.2 item 6). From the mezzanine. Optional. A nice "how do I get that?" tease. **GOOD**.
- Phone Booth perks are in the stair nook [V] (SYS). That is where Shelly stops. Hand check that a player can use the booth without being stared at. [I]

### Spot 10. Security Office (upper, x 2 to 26, z 2 to 18)

- See: monitors that show the 3-digit code within 3 m [V] (L1.2 item 7). Lever L1 for the gallery cases at (21, 3).
- Monitor Mo starts at (11, 5), on top of the monitors, and waits there 20 s. Then he walks east about 38 m at 1.8 m/s (about 21 s) through the Laser Hall to (49, 7), waits 4 s, and walks back [V route and waits, I timings] (L1.3).
- So the monitors are clear for roughly 46 s of every 66 s, and during that window Mo is walking to, standing at, or leaving the keypad [I].
- Think: "Wait for him to leave, read, tell my friend." **GOOD**. This is the best designed encounter in the level and nobody will know it was designed. [J]
- The Doodle donut lure for Mo is not wired [V] (L1.3, DR 23). Players who try the obvious joke get nothing.

### Spot 11. Laser Hall (upper, x 28 to 52, z 2 to 10)

- See: laser beams at x 36 to 38 across the full 8 m width, at heights 0.6, 1.1 and 1.6 m [V] (L1.1, L1.2 item 8). Keypad at (51, 5), vault door at (53, 7).
- Touch a beam: knocked out 4 s and alarm +1 [V].
- Layout fact: the Security Office door is at (27, 7), west of the lasers. The mezzanine door is at (41, 11), east of them [V] (L1.1). So the reader arrives from the west and the typist from the east, with the lasers between them [I].
- Think: with two players, "you read, I type" happens by itself. With Shrink one player crawls under. **GOOD**.
- Comms problem: the six quick-chat lines carry no digits [V] (L1.5). The digests do not mention voice. A crew without voice chat has no in-game way to pass three numbers. [I]
- Solo problem: read the code, then either cross with Shrink or walk all the way round by the atrium stairs. That is a long backtrack with a code in your head. **BORED**. [J]

### Spot 12. The Vault (upper, x 54 to 78, z 2 to 26)

- See: the Centerpiece at (65, 17) under the only shadowed spotlight in the level [V] (L1.2, L1.7). Grow at (59, 7), 6 m inside the door on the way in. Phase at (73, 7) [V].
- The spotlight is a correct "weenie". Grow, the answer to "too heavy", is the first thing you pass. **GOOD** layout. [J]
- Do: lift. A solo lift shows "TOO HEAVY! Get a teammate to grab on (or get Grown)" [V] (L1.2 item 10). Solo carry 3.0 m/s, duo 5.0 m/s, neither can sprint, Grown carrier 8.0 m/s [V].
- Trap: Phase drops a carried item [V] (SYS). A player who takes Phase and uses it mid-carry drops the prize with no warning in the chip text ("PHASE: WALK THROUGH WALLS") [V chip text, J].

### Spot 13. The getaway (48 s)

- See: objective "Get out before the lair comes down" or "Grab the prize and run" [V] (L1.2). The front door closes [V] (L1.4). Floors fall at 5.3, 13.3, 21.3 and 26.7 s, gallery strips from 37.3 s, shelves at 42.7 s, lose at 48 s [V] (L1.4).
- The statue topple at "60 s" is a story line only, not a physical event [V] (L1.4, DR 24). The level's landmark does nothing in the climax.
- Do: hold Shift. Nothing happens and nothing says why [V] (SYS, L1.8). This is the owner's bug at the worst possible time.
- Bot numbers, guards off, solo carry: planted car route carry 36.0 s, 12.0 s left. Long way carry 37.6 s, 10.5 s left [V] (L1.9). Design target for a planted route is 20 to 40 s left [V] (L1.9).
- So the plant from Spot 1 bought about 1.5 s [I]. The car spot (9, 43) and the long-way exit (moved to the street's west end, L1.4) finish in the same corner of the map [I].
- With guards on, the bots did not finish and were caught 4 times [V] (L1.9).
- The shortest exit exists and is hidden: the Big Door spot at (65, 27) is on the vault's south wall, 10 m from the Centerpiece, and the zipline anchor is at (75, 37) on the terrace beyond it, roughly 24 m in total [V coordinates, I distance]. Big Door is Doodle plus Grow, 3 m wide, open 15 s [V] (L1.4). It needs the zipline planted, which Spot 1 made invisible.
- Feel: tense, but for most first crews it ends in a loss they cannot explain. **UNFAIR** as tuned, **GOOD** as a concept. [J]

---

## (c) Problems ranked by impact

### P0: fix before any human playtest

**P0-1. The objective arrow walks new players into Doorman Dale.**
- Evidence: "Find a way inside" targets the `front_door` [V] (L1.2). Dale stands at (67, 41), 2 m in front of the door at (67, 39), facing the street [V] (L1.1, L1.3). His sneeze window is not wired [V] (DR 17). No cone is drawn [V] (SYS).
- Fix (MAIN): while no hero is in the suit, point "Find a way inside" at the Big Guy suit at (41, 47) and change the line to "Find a disguise". Once any hero has boarded, switch to the front door with the line "Walk in like you own the place". If the crew opens another entry first, drop the line.
- Fix (MAIN): wire Dale's sneeze. Add `sneeze_period_s: 30` and `sneeze_s: 2` to g1 in the level JSON; the code already reads those keys [V] (L1.3). Raise `sneeze_s` to 3 for Level 1 so a walk-speed player can cover the 5 m [J].
- Request to ART: a velvet rope and a pool of warm light from the door to about z 47, so the space Dale owns reads as "his" from 20 m away. A lit "STAFF COSTUMES" sign on the van at (41, 47).
- Owner: MAIN for logic, ART for the light and sign.

**P0-2. One catch means lockdown and a permanent alarm floor.**
- Evidence: caught sets alarm to max(alarm+1, 2), capped at 2, so any single catch is lockdown [V] (L1.3). Floor becomes 1 for the run [V]. Lockdown rotates the code, drops two shutters and makes guards chase on sight [V].
- Fix (MAIN): on Level 01, the first catch of a run raises the alarm to 1 only. Lockdown starts on the second catch. Keep the Monologue and the cell. Set the alarm floor only from the second catch.
- Fix (MAIN): when lockdown does fire, show one caption: "LOCKDOWN. Doors are shut. The code has changed." The digests list no explanation for it (L1.6).
- Owner: MAIN.

**P0-3. A chasing guard is faster than a sprinting hero.**
- Evidence: chase 6.6 m/s, x1.25 at alarm 1 and up = 8.25 m/s; hero sprint 8.0 [V numbers] (L1.3, SYS). Spotting raises alarm 1 at chase start [V], so the boost applies to the very first chase [I]. MAIN should confirm the order.
- Fix (MAIN): Level 01 alarm speed multiplier 1.25 down to 1.10 (chase 7.26 m/s). A sprinting hero then gains about 0.7 m every second and can break line of sight around a corner. Keep 1.25 for later levels.
- Why: in a first level, running away must be a valid plan. If it is not, every spot becomes a catch and every catch becomes P0-2. [J]
- Owner: MAIN.

**P0-4. Shift does nothing in three Level 1 states, with no feedback.**
- Evidence: no sprint in the Big Guy suit, while carrying (solo or duo), or while crouched; no feedback when blocked [V] (L1.8, SYS). The sprint chip can only appear on the street [V] (L1.8).
- Level 1 hand-off (the general fix belongs to the movement-feel thread): the first time Shift is held in each state, show one chip for 3 s.
  - In the suit: "THE SUIT DOES NOT RUN"
  - Solo carry: "TOO HEAVY TO RUN. GET A MATE TO GRAB ON"
  - Duo carry: "CARRYING. NO RUNNING"
  - Crouched: "STAND UP TO RUN"
- Add a short dull "nope" sound on every blocked press after the first.
- Owner: MAIN. GPT for the sound.

**P0-5. The waypoint points through the ceiling.**
- Evidence: the Security Office is directly above the gallery, same x range [V] (L1.1). The waypoint is an arrow and a distance [V] (L1.7). No minimap, compass or floor arrows [V] (L1.7).
- Fix (MAIN): when the target is more than 3 m above or below the player, point the arrow at the nearest stair or ladder that leads there, and add an up or down chevron and the word "UPSTAIRS" or "DOWNSTAIRS" under the distance. Stair anchors: atrium stairs (50, 34), back stair (4, 21), roof ladder (29, 37) [V positions] (L1.1).
- Request to ART: make each staircase a landmark you can see across the room. Warm light on the atrium stairs at x 49 to 52, z 31 to 38, and a brass "SECURITY" sign with an up arrow at the back stair in the gallery corner (4, 21).
- Owner: MAIN, ART.

**P0-6. The keycard is the hub of the level and its quiet solution is unsignposted.**
- Evidence: card at (63, 21), Darlene at (63, 19) facing it [V]. Cases need the card, lever L1 upstairs, or a smash [V]. The back stair's top door needs the card or Phase [V]. Phase is in the vault [V]. The laser route to the office needs Shrink, Phase or Swap [V]. So without the card, the quiet tools are behind things that need the quiet tools [I]. Only the suit's 4.5 m Arms reach [V] solves it cleanly [I].
- Fix (MAIN): move the keycard to the south-west corner of the desk, about (61, 22.5). That is 4 m from Darlene and off her centre line, still inside Arms reach from the public side [I]. A crouched non-suit hero then has a risky but real grab.
- Fix (MAIN): give Darlene a look-away. Reuse the sneeze keys from P0-1 as a "checks her phone" beat: 3 s every 20 s.
- Fix (MAIN): hand-check the turnstile question from Spot 6. If the turnstile line is between the front door and the desk, move the card to the door side of it, about (63, 30).
- Add an objective line when the lobby is first entered: "Lift the keycard from the desk".
- Request to ART: a desk lamp pooled on the card so it is the brightest object in the lobby.
- Owner: MAIN, ART.

**P0-7. The getaway does not fit its clock for a solo carrier, and the clock ignores player count.**
- Evidence: 48 s for any player count [V] (L1.4, L1.5). Solo carry 36.0 s leaves 12.0 s with guards off, below the 20 to 40 s target [V] (L1.9). Bots with guards on did not finish [V].
- Fix (MAIN): collapse 60 s for 1 player, 48 s for 2 to 4. Keep the scaled floor-fall times.
- Fix (MAIN): put "or get Grown" first for solo players. Solo lift text: "TOO HEAVY! GROW to carry it alone". Group text stays as is.
- Then re-run the bot harness with the duo grab, which has never been measured [V] (L1.9). My rough estimate is 36.0 x 3/5 = about 22 s of carry, about 26 s left [I, crude].
- Owner: MAIN.

### P1: fix before calling Level 1 the baseline

**P1-1. Planting the getaway is weightless and nearly worthless.**
- Evidence: instant press [V] (DR 19). Nearest spot is always the car from spawn [I]. Planted beats unplanted by 1.5 s in bot runs [V numbers, I difference] (L1.9). Design intent is "about 30 seconds" [V] (L1.4).
- Fix (MAIN): 1.5 s hold on both plant spots, with a caption on completion: "Getaway set: ICE-CREAM TRUCK, west alley" or "Getaway set: ZIPLINE, east terrace".
- Fix (MAIN): show both plant spots as two labelled markers during "Plant your getaway" ("TRUCK 10 m", "ZIPLINE 70 m, up high") instead of one arrow.
- Fix (MAIN): retune until a planted exit beats the long way by at least 15 s in bot runs. The cheapest lever is the `long_way_exit_cells` rect in the difficulty block, since it and the car currently end in the same corner [I].
- Request to ART: a lit zipline cable visible from the street running from the terrace rail at (75, 37) to its end at (75, 53) [V end point, L1.4], so players can see option two without being told.
- Owner: MAIN, ART.

**P1-2. Doodle, the only street power, is off the path and unannounced.**
- Evidence: canister at (25, 53), no gate, no objective line during RIDE_IN [V] (L1.2). "Take back a power" appears later [V] (SYS).
- Fix (MAIN): add an optional line under "Plant your getaway": "Grab the DOODLE from the news box".
- Request to ART: a flickering lit news box with a gold glow, on the kerb at (25, 53), with the lamp post above it the brightest on the west half of the street.
- Owner: MAIN, ART.

**P1-3. The dock entry looks open but is closed to a new crew.**
- Evidence: lever L2 at (5, 35) is inside the dock; the shutter is at (13, 39) [V]. The vent needs Shrink, which is inside [V].
- Fix (MAIN): add a second, outside control for the shutter: a chain hoist at about (16, 40) that needs two heroes holding E for 3 s, or one Stretch pull. This gives a crew without the suit a co-op way in.
- Alternative if that is too much work: confirm a Doodle door works on the dock wall and add a chalk outline there.
- Request to ART: a chalk door outline on the alley wall near (9, 39) as a hint for Doodle.
- Owner: MAIN, ART.

**P1-4. Two guards cover the only public staircase.**
- Evidence: Shelly stops 3 s at (49, 29); stairs start at z 31 [V, I]. Morris passes the stair head at (49, 35) on a 38 s loop with no waits [V, I]. Design placed Shelly's stop at the statue (DR 18).
- Fix (MAIN): move Shelly's wait key from `"24,14"` to `"15,17"` as the design note says, so she pauses at (31, 35) on the far side of the atrium.
- Fix (MAIN): give Morris a 4 s wait at (31, 15), the corner furthest from the stairs, so the stair head has a clear, learnable gap.
- Owner: MAIN.

**P1-5. Guards have no drawn vision cone, and crouching is not quieter.**
- Evidence: no cone mesh, no growing "?" [V] (SYS). Crouch noise equals walk noise; crouch-walk at 2.5 m/s is over the 1.0 m/s hearing threshold [V] (SYS, L1.3).
- Level 1 hand-off (cone style belongs to the HUD thread): on Level 1 only, draw a faint floor cone for static guards Dale and Darlene. They are the two guards the critical path forces you past.
- Fix (MAIN): crouch-walking makes no sound. Every stealth player assumes this already.
- Owner: MAIN.

**P1-6. The code has no in-game way to travel between players.**
- Evidence: quick chat has six fixed lines, none with digits [V] (L1.5). Monitors and keypad are about 40 m apart with lasers between [V positions, I distance].
- Fix (MAIN): after a hero reads the monitor, add a seventh quick-chat line for that hero only: "The code is 4-7-1" (live digits). The reader still has to choose to say it, so the co-op beat survives.
- Keep the code off everyone else's HUD until it is spoken. [J]
- Owner: MAIN.

**P1-7. The Mo see-saw is invisible.**
- Evidence: Mo's 20 s at the monitors and 4 s at the keypad, about 66 s cycle [V, I] (L1.3).
- Fix (MAIN): two barks. Leaving the monitors: "Right. Rounds." Arriving at the keypad: "Still locked. Good." Players learn the rhythm by ear.
- Fix (MAIN): wire the Doodle donut lure for Mo (DR 23). The joke is already written in the story data [V] (L1.6).
- Request to ART: a swivel chair and a coffee mug at (11, 5) so "this is where he sits" reads when he is away.
- Owner: MAIN, ART.

**P1-8. The Big Door shortcut is the level's best moment and nobody will find it.**
- Evidence: Big Door spot at (65, 27), zipline at (75, 37), Centerpiece at (65, 17) [V]. Fusion spots are decor only and fusions work anywhere [V, I] (L1.4).
- Fix (MAIN): side objective when a crew holds both Doodle and Grow inside the vault: "Draw a BIG DOOR (Doodle + Grow high-five)". Waypoint on (65, 27).
- Fix (MAIN): a fusion that fails currently knocks both heroes out for 1 s [V] (SYS). On Level 1 make a failed high-five a 0.4 s stumble with a "clap missed" sound. Do not punish the experiment the game is asking for. Also refund the cooldown on a Big Door miss [I per SYS].
- Request to ART: a cracked plaster panel 3 m wide by 4 m tall on the vault south wall at (65, 27) with daylight-blue light leaking through, and a matching chalk outline on the terrace side.
- Owner: MAIN, ART.

**P1-9. The statue does nothing in the climax.**
- Evidence: topple is a story beat only [V] (DR 24).
- Fix (MAIN): at 60 percent of the collapse (about 29 s) drop the statue as a static ramp from the mezzanine edge to the atrium floor. If the physics is too costly, swap in a pre-posed fallen mesh behind a 0.5 s dust burst.
- Request to ART: the fallen-statue mesh and dust. GPT can supply a fallen pose asset.
- Owner: MAIN, ART, GPT.

**P1-10. Powers have no anticipation and no hit-stop.**
- Evidence: no hit-stop or freeze, no wind-up [V] (SYS). The vision doc asks for 120 ms.
- Level 1 hand-off (global juice belongs elsewhere): three moments must land in this level. The Centerpiece lift (120 ms freeze, camera dip, spotlight snap to red). The case opening (glass slide, gold burst, power name stamp). The successful high-five (80 ms freeze, clap, ring).
- Fix (MAIN): early toggle-off of Grow, Shrink and Phase is not sent to the host, so a re-press is silently rejected [I per SYS]. Send it, or show the cooldown.
- Owner: MAIN. GPT for sounds.

### P2: polish

**P2-1. The street is 59 m of nothing after the plant.** Request to ART: three beats on the line of travel. The lit news box (25, 53), the van with the costume sign (41, 47), and gala guests in a queue from x 55 to 63 as a visual "do not cut through here". [J]

**P2-2. Phase silently drops the prize.** [V] (SYS). Fix (MAIN): change the chip to "PHASE: WALK THROUGH WALLS. DROPS WHAT YOU CARRY". Owner: MAIN.

**P2-3. Window smash costs noise, not alarm, against the design.** [V] (DR 26). I prefer the code's version: 3 s hold and a 12 m noise is fair for a no-plant exit. Update the doc, not the code. Owner: MAIN (doc).

**P2-4. No cell counter.** [V] (L1.3). Fix (MAIN): reuse the side line "Free <name> from the cell" as a pulsing crew-strip icon. Hand-check that rescuers can reach the cell door at (73, 11) during lockdown, since the atrium-lobby door at (53, 21) shutters [V] and the other route is the front door and turnstile [I].

**P2-5. Medals and "Ghost" are not built.** [V] (L1.4). Without them a clean run and a messy run end the same. Fix (MAIN): three medals on the results screen from `build_summary` fields that already exist: Ghost (max_alarm 0), No One Left Behind (everyone at the exit), Photo Finish (under 5 s left). Owner: MAIN.

**P2-6. Design docs still say 90 s collapse, 45 s Gary, 20 s cooldown, valet and fence camera.** [V] (DR 14, 15, 22, 25). Fix: one pass to mark the stale lines so the next reviewer does not chase them. Owner: MAIN (docs).

**P2-7. Door snags.** Explorer bots stop at (52.4, 0, 21.6) and (27.6, 0, 13.3), which sit at the two lockdown doorways (53, 21) and (27, 13) [V positions, I match] (L1.9, L1.1). A snag on a chase route turns into a catch. Hand-check both thresholds. Owner: MAIN.

**P2-8. Frame rate is unmeasured on real hardware.** [V] (L1.7). Note for ART before adding lights: 18 omnis and two shadowed lights is the current budget.

---

## Lens notes not covered above

**Pacing.** Proposed beat map, low to high tension [J]:

| Minute | Beat | Intensity | Purpose |
|---|---|---|---|
| 0 to 1 | Street: Doodle, plant | 1 | Safe room. Learn the map and the choice. |
| 1 to 3 | Suit and Dale | 2 | First laugh. First guard, low stakes. |
| 3 to 5 | Lobby and keycard | 3 | First real risk. |
| 5 to 8 | Gallery cases, new powers | 2 | Release and reward. Play with toys. |
| 8 to 11 | Atrium stairs, Mo, code | 4 | The stealth exam. |
| 11 to 13 | Lasers, keypad, vault | 3 then 1 | Tension then the quiet "we are in". |
| 13 to 14 | Lift and getaway | 5 | The scramble. |

- The level has no designed breather indoors. The Loading Dock is one by accident: no guard route enters it [I from routes, L1.3]. Request to ART: dress it as a calm back-of-house room, and MAIN: put nothing dangerous in it.
- 30-second loop: watch a guard, pick a gap, cross. It works only once cones and stair gaps are readable (P1-4, P1-5).
- 5-minute loop: get a tool, use it to open the next area. It works once the keycard is obtainable (P0-6).
- Session loop: try a different plant and entry next run. It works once the plant matters (P1-1) and medals exist (P2-5).

**Co-op.** Good reasons to split exist: reader and typist, suit seats, duo carry [V] (L1.5). Reasons to regroup exist: revive 2 s, cell rescue 2 s, fusions within 2 m [V]. Risks:
- Carry player: whoever knows the level can do most of it alone except the suit and the duo carry. The duo carry is the only hard "need a friend" moment and it comes last. P1-3's two-person hoist adds one at the start. [J]
- Solo: no BUDDY on Level 1 [V] (L1.5), so no fusions, no duo carry, no Big Door. Solo is a different and thinner level. Say so on the level card rather than pretend. [J]
- The suit with 2 or 3 players merges seats [V] (SYS). Hand-check that a two-player suit still gives both people something to do every few seconds.

**Stealth fairness.** The detection numbers are fair: 0.8 s point blank, about 2.7 s at the 14 m edge, doubled if you stand still [V numbers, I edge time: 1 / (1.25 x 0.3)] (L1.3). Sound alone cannot start a chase [V]. Guards do not alert each other [V] (SYS). These are forgiving and right for a first level. What is not fair is the consequence chain: spot, outrun, catch, lockdown (P0-2, P0-3).

**Loud versus quiet.** Loud options exist and are priced: smash a case +1, touch a laser +1, two wrong codes +1 [V] (L1.2). That is a clean menu. But the alarm cools one step per 30 s [V] and loud costs nothing lasting until a catch. Good. Keep it.

---

## (d) Fun test

| Beat | Fun? | Why |
|---|---|---|
| Cold open and spawn | Unsure | 15 s of panels then an empty street. Depends on art and music. |
| Planting the getaway | No | One instant press, one visible option, 1.5 s of value. |
| Grabbing Doodle | Unsure | Fun if found. Most will miss it. |
| Meeting Dale on foot | No | The arrow leads you into a guard who then outruns you. |
| Big Guy suit through the front door | Yes | Four people in one coat is the game's best joke. Needs the Shift chip. |
| Stealing the keycard in the suit | Yes | Clear target, clear risk, team coordination. |
| Stealing the keycard on foot | No | Reads as impossible at 2 m. |
| Opening gallery cases, first powers | Yes | Reward, jokes on plaques, a patrol to time. |
| Finding the way upstairs | No | The arrow lies about distance. Two guards on one stair. |
| Swap in the statue crown | Yes | A visible tease with a clever reach. Optional. |
| Reading the code past Mo | Yes | Readable timing, real tension. Better with barks. |
| Passing the code to a friend | Unsure | Great on voice. Impossible without it. |
| Lasers | Yes | Clear rule, three answers, fair penalty. |
| Entering the vault | Yes | Spotlit prize, Grow on the path. A proper reveal. |
| Lifting the Centerpiece | Unsure | "Too heavy" is a good surprise. No hit-stop, so it will feel flat. |
| Getaway with a teammate grabbing on | Unsure | Probably the best two minutes in the level. Never measured. |
| Getaway solo | No | 12 s spare with no guards. Shift does nothing. |
| Big Door to the zipline | Yes | The dream finish. Nobody will find it today. |
| Getting caught and rescued | Unsure | Monologue and cell are funny. Lockdown after one catch sours it. |
| Statue falls | No | It does not fall. |

Count: 8 yes, 6 no, 6 unsure. The "no" rows are mostly in the first five minutes and the last one. The middle of the level is where the fun already is. [J]

---

## (e) Ten questions for real players

Ask after one run, before explaining anything.

1. In the first minute, what did you think you were supposed to do? Where did you go first?
2. Did you notice you had a choice of getaway? What made you pick the one you picked?
3. Tell me about the first time a guard saw you. Did it feel like your mistake or the game's?
4. Was there a moment you pressed a key and nothing happened? Which key, and where?
5. Where were you when you last felt lost? What were you looking for?
6. How did you get the keycard? Did you see another way you could have done it?
7. How did your crew pass the vault code around? Was that fun or a chore?
8. Which power did you enjoy most, and what did you do with it? Was there one you never used?
9. Was there a moment you needed a teammate and it felt good? Was there a moment you felt you were just following someone?
10. When the building started to fall, did you know where to go? Did the ending feel close, hopeless, or easy?

Also record, without asking: time to first guard contact, number of catches, which entry, which exit, whether anyone used the duo grab, whether any fusion happened, and collapse seconds left.

---

## Hand-check list (things the digests could not settle)

1. Does the turnstile line span the lobby between the front door (z 39) and the desk (z 21)?
2. Does spotting apply the x1.25 chase boost to the first chase (P0-3)?
3. What prompt and hint does the Big Guy suit show on the street?
4. Does a Doodle door work on the museum's outer walls and on the dock shutter?
5. When does RIDE_IN end, and can the zipline at (75, 37) be planted before then by a new crew?
6. Do the fire escape, skylight and Grow shutter lift work in code? All three are "not verified" (L1.1).
7. Does the Elevator fusion work on Level 1? No `phase_floor` bodies were found (L1.4).
8. Can rescuers reach the cell door at (73, 11) during lockdown without Doodle?
9. Can the Phone Booth in the stair nook be used while Shelly is at her stop?
10. Do canisters glow gold in the rendered build (L1.7)?

## Fact check

Every [V] line above was checked once against the two digests before saving. Timings marked [I] are my arithmetic from digest coordinates and speeds. Route distances for the Big Door exit and the duo carry estimate are straight-line approximations and should not be quoted as measurements.
