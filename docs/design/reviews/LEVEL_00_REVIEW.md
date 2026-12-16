# Level 00 "Orientation Day": tutorial review

Reviewer lens: onboarding and first-time-user experience for a 1 to 4 player co-op stealth heist.
Scope: the per-step critique and concrete fixes for Level 00 only. The global onboarding concept, HUD style and movement feel belong to the Director thread. Level 01 art belongs to its own thread.

**Sources.** Every fact below comes from two digests: `/tmp/digest_L0_L1.md` (cited as L0.1 to L0.9, L1.x, DR#n for the Discrepancy Register) and `/tmp/digest_systems_key.md` (cited as SYS). I did not play the build. Nobody has: there is no Level 00 playtest log and the bot harness runs Level 01 only (L0.9). Anything marked **ESTIMATE** is my arithmetic from digest numbers. Anything marked **CHECK** is a likely problem that someone must confirm in the running game.

**Owner tags.** MAIN = core code thread. ART = art thread. GPT = I have assumed this means the thread that writes copy, voice lines and sound briefs. Reassign if that is wrong.

Words in *italics* on first use are explained in `GLOSSARY.md` in this folder.

---

## (a) Verdict in plain words

1. The 8-step cut is the right shape. It is short, it has one goal line at a time, and it ends on a good joke. Keep the structure.
2. It still fails the one test that matters: a first-timer can press a key and get nothing back, several times, with no explanation.
3. The "held Shift, nothing happened" bug has four separate causes in this level. The worst one hits in the last 30 seconds, when the Mug quietly turns sprint off during the escape.
4. The boom gate is a trap. Its timer starts about 1 metre after you land the jump, before you have read "HOLD TO SPRINT". Then it gives up and lets you through without ever sprinting.
5. The stealth room tells you "Trevor sees in a cone" and shows no cone. The hint says "CROUCH TO HIDE" but crouching is no quieter than walking.
6. When you get lost, the game says one line after 25 seconds and then never helps again.
7. Three things Level 01 needs on its first screen are never taught here: planting the getaway, reviving a teammate, and pinging.
8. In a group, one experienced player can finish steps 6 to 8 for everybody. The others learn nothing about powers or fusions.
9. With friends, the level tells everyone to take SHRINK, then asks them to do a fusion that needs SHRINK plus STRETCH. That likely knocks both players out with no reason given (CHECK).
10. None of this needs new systems. It is about 15 small trigger, number and wording changes, plus one visible cone and one rescue ladder. Do the five P0 items before anything else.

---

## (b) Walkthrough as a first-time player

Route in the build: Car park, Reception, Sneak hall, Trust room, Sample Lab, Gym, Heavy Bay, Stairwell, Office (L0.1). About 230 m of travel in total, under a minute of pure walking (ESTIMATE from L0.1 coordinates). A smooth first run should take 3 to 5 minutes (ESTIMATE, unmeasured).

### Cold open (about 15 s)
- **What happens.** Three text panels, 4.5 s each. Any key or click skips (L0.6).
- **Player thinks.** "Is it loading?" They press W or click, and the story is gone.
- **Failure point.** The only line that says what today is about ("SNEAK IN. STEAL SOME SAMPLES BACK. DON'T TOUCH THE MUG.") is the third panel, the one most likely to be skipped.

### Step 1, walk: "Reach the STAFF door"
- **What happens.** Spawn at x 61 to 67, z 41 in a fenced 72 x 8 m car park. Chip says MOVE. The step completes after 5.0 m from spawn in any direction (L0.1, L0.2, L0.6).
- **Player thinks.** "OK, the staff door." Five metres later the goal changes to "Hop the barrier". "Did I reach it? Where was it?"
- **Failure points.** The goal line names a door that is 54 to 60 m away (ESTIMATE: door at x 7, L0.1) and then vanishes. Walking the wrong way (east) also completes the step. Looking around with the mouse is never prompted.
- **What is good.** The car park is a long fenced strip, so it works as a *funnel*. It is hard to get truly lost here.

### Step 2, jump: "Hop the barrier"
- **What happens.** Barrier at x 49. JUMP chip only appears within 7.0 m. Completes at x < 48 (L0.2, L0.6).
- **Player thinks.** "Easy." This step works.
- **Failure point.** None of note. It ends 1 m before the next trap begins.

### Step 3, sprint: "Beat the boom gate"
- **What happens.** Crossing x 47 starts the gate timer: open 3.1 s. You must be past x 26, which is 21 m away. Walking takes 4.2 s and misses. Sprinting takes 2.6 s plus a 0.30 s ramp (L0.4, L0.8).
- **Player thinks.** They land the jump at x 48, the goal text changes, Brenda starts a new line, and the gate is already counting. They look for the Shift key. The gate shuts in their face. "I'm holding Shift. Nothing is happening."
- **Failure points.**
  - The timer starts 1 m after the jump ends (ESTIMATE: 48 minus 47). There is no reading time.
  - The sprint margin is about 0.4 s (ESTIMATE: 3.1 minus roughly 2.7). Tight for a first attempt.
  - Sprint looks the same as running: same clip, same rate, only a 7 to 8 degree FOV kick (L0.8, SYS).
  - Holding Shift at a closed gate does nothing (L0.8 item 5).
  - The chip counts as "done" when the key is held, even standing still (L0.8).
  - After 2 misses the gate stays up for good (L0.4). The step then completes by position (L0.2). You can pass without sprinting once.

### Step 4, badge: "Badge in at the door"
- **What happens.** Hold 1.5 s on a gold "STAFF BADGE" reader. Chip "HOLD TO SCAN" within 9.0 m. One scan opens the door for everybody (L0.1, L0.5, L0.6).
- **Player thinks.** "Hold, got it." This works for the first player.
- **Failure point.** Players two to four walk through an open door and the step completes for them by position (z < 35.5). They never learn hold-to-interact, which Level 01 uses for revive, cell rescue and the window smash (L1.5, L1.4).

### Step 5, sneak: "Slip past Trevor"
- **What happens.** A 12 x 20 m hall. Trevor loops a 36 m rectangle in 27.5 s. He sees 14 m in a 100 degree cone. He notices anyone within 2 m at any angle. He hears walking at 3 m and sprinting at 9 m (L0.3). Chip: "CROUCH TO HIDE".
- **Player thinks.** "Brenda says he sees in a cone. Where is the cone?" They crouch as told. Nothing visibly changes. They get bored of crawling at 2.5 m/s, hold Shift, and nothing happens because sprint is off while crouched (L0.8).
- **Failure points.**
  - No vision cone is drawn anywhere. The "training aid" floor cone in the design was not built (L0.3, SYS).
  - Crouch is exactly as loud as walking (SYS). The only cover the digest lists is 2.0 m crates, which already block sight while standing (L0.3). So the chip teaches a move with no clear benefit (CHECK).
  - Trevor pauses 3 s at world (11, 17), about 7 m from the entry door at (7, 23) (ESTIMATE). If he faces the door, a player walking in can be chased in about 2 s (ESTIMATE: suspicion roughly 0.8 per second at that distance if the falloff is linear, then the 0.6 s "!" beat). That is before they finish reading the chip (CHECK).
  - The player has just been taught to sprint. Sprinting here is heard at 9 m. Noise is never mentioned.
  - Getting caught raises the alarm to 1. For the next 20 s Trevor sees 18.2 m and chases at 8.25 m/s, faster than the hero's 8.0 sprint (L0.3). The Time-Out is 5 s, so the player walks back in while he is at his most dangerous. Failing makes the lesson harder.
- **What is good.** The Time-Out Corner is a fast, funny, non-punishing reset, and a teammate can unhook you.

### Trust room (no step)
- **What happens.** A 16 x 10 m room. The lever puzzle was cut. The far door opens for the first hero who walks in (L0.1).
- **Player thinks.** "What is this room for?" It is *dead space*.

### Step 6, sample and vent: "Take a free SHRINK sample", then "Shrink, then use the vent"
- **What happens.** Shrink canister at (37, 5), Stretch at (45, 5). The vent button fires when a hero smaller than 0.6 scale is within 1.1 m. That opens the gym door for everyone (L0.1, L0.2).
- **Player thinks.** "My first power!" This is the best moment in the level. It arrives late, after five movement and stealth steps.
- **Failure points.**
  - Shrink lasts 12 s with a 6 s cooldown. If the player switches it off early, the host still runs the full cooldown and a re-press is silently rejected (SYS, inferred there). Another "pressed a key, nothing happened".
  - Stretch sits in the room, is never named by a goal, and no gate needs it (L0.2). It reads as either a mistake or a secret.
  - The `vent` flag is shared. One player shrinks, everyone's step completes (L0.2).
  - A full-size hero standing on a shrunk one knocks them out for 3 s (SYS). Four players crowding one vent button will do this by accident.
  - The vent button and the buzzer are marked with red spheres (L0.7). Everywhere else in this level gold means "go here" and the nudge line says "Follow the gold marker".

### Step 7, fusion: "High-five BUDDY" or "High-five a teammate"
- **What happens.** Solo: press F within 2.6 m of BUDDY and you are launched to a buzzer 10 m up (0.85 s flight). With teammates: both press F within 0.6 s, within about 2 m. A failed fusion knocks both out for 1 s (L0.2, L0.5, SYS).
- **Player thinks (solo).** "Brenda said don't high-five BUDDY, the goal says do." They do it. It works. Good joke, good beat.
- **Player thinks (with friends).** "We both have Shrink. We pressed F. We both fell over. Why?"
- **Failure points.**
  - The goal told every player to take SHRINK. Pocket Rocket is Shrink plus Stretch (SYS). Two Shrink holders likely cannot fuse (CHECK). The "wrong pair" line exists only for BUDDY (L0.5).
  - The 0.6 s window has no countdown or "your partner is ready" cue. Online, that is a guess.
  - BUDDY only steps in after 45 s stuck (L0.5).
  - The `buzzer` flag is shared and is a reach check of 2.2 m (L0.2). Passengers learn nothing.

### Step 8, mug and getaway: "Grab the boss's MUG", then "Get out before the roof comes down"
- **What happens.** The buzzer opens three doors at once: Arts and Crafts (49, 17), Heavy Bay (49, 27) and the shutter (63, 27) (L0.1). The Mug is upstairs at (55, 27), y 6. Lifting it starts a 30 s collapse (40 s solo). The carrier cannot sprint. The fire exit unlocks 12 s after the lift unless someone planted the cone. Win at z > 36.5 in the car park (L0.2, L0.4).
- **Player thinks.** "Three doors. Which one?" Arts and Crafts is a 20 x 16 m empty room (Doug was cut). Then: "The arrow says the Mug is right here." It is, 6 m above their head. The Heavy Bay sits directly under the office (L0.1 rects). Then, Mug in hand, alarm blaring: "RUN!" They hold Shift. Nothing.
- **Failure points.**
  - A straight-line waypoint to a target on the floor above points at the ceiling (CHECK: the digest shows one target per step and no routed waypoints, L0.7).
  - The Mug turns sprint off with no message, sound or animation (L0.4, L0.8, SYS). This is the peak-stress moment of the level.
  - Nobody was ever told about the cone. So the fire exit is locked when they arrive (about 7 s after the lift, ESTIMATE) and they wait about 5 s at a dead door before the "override" line.
  - Level 01's very first objective is "Plant your getaway" (L1.2). This level has the prop for it and skips the lesson.
- **What is good.** Losing resets only the office after 2.5 s, not the whole level. The certificate with misspelled names is a strong ending.

---

## (c) Problems, ranked, with concrete fixes

### P0: fix before anyone else plays

**P0-1. Shift can do nothing, and the game never says why.** *(L0.8, L0.4, SYS)*
Four silent cases in this level: carrying the Mug, crouching, standing at a closed boom gate, and being frozen. Sprint itself has almost no visible tell.
- Fix A (MAIN): when the sprint key is pressed while sprint is blocked, show a chip for 2.0 s, at most once every 4 s, with a soft "denied" tick. Wording by cause: `CARRYING: NO SPRINT` / `STAND UP TO SPRINT` / `CAN'T MOVE YET`.
- Fix B (MAIN): on the first Mug lift, show `HEAVY! NO SPRINT WHILE CARRYING` for 4 s and play a strained grunt. Keep the rule. Level 01's prize also blocks sprint (L1.2), so this is a true lesson and should be said out loud here.
- Fix C (GPT): one Brenda line on the lift: "Company property is heavy. Walk it out."
- Fix D (MAIN): the "HOLD TO SPRINT" chip completes only after 1.0 s of real sprint speed (above 7.5 m/s, the same threshold guards use to hear a sprint, L0.3), not on key-down.
- Sprint animation, speed lines and camera feel are the Director thread's call. From this review: until sprint looks different from running, no tutorial text can fix it.

**P0-2. The boom gate tests sprint before it teaches it, then lets you skip it.** *(L0.4, L0.2, DR#3)*
- Fix A (MAIN): start the gate timer only when the hero crosses the lane start line **and** the sprint goal has been on screen for at least 2.0 s. Otherwise hold the gate shut and pulse the chip.
- Fix B (MAIN): raise `BOOM_OPEN` from 3.1 to 3.6 s. Sprint margin goes from about 0.4 s to about 0.9 s. Walking (4.2 s) still misses by 0.6 s, so the lesson survives.
- Fix C (ART): paint a wide yellow START line across the lane at x 47 and put a three-lamp countdown on the gate arm (green, amber, red). Play a ratchet tick that speeds up.
- Fix D (MAIN): after 2 misses, do not just lift the gate. Lift it **and** keep the goal as `Sprint to the STAFF door` until the hero has sprinted for 1.5 s in total. Never block progress, but do not tick the step until Shift has worked once.
- Fix E (GPT): on a miss, Brenda once: "Too slow. Hold it down like you mean it."

**P0-3. A lost player gets one line of help, once.** *(L0.6, L0.7, SYS)*
The only rescue is "Still there? Follow the gold marker." after 25 s, one time. Subtitles show for 6 s and never repeat. There is no goal history.
- Fix (MAIN, with GPT for lines): build the rescue ladder in section (e).
- Fix (MAIN): route the waypoint through doorways. For step 8 use three stops in order: Heavy Bay door (49, 27), foot of the stairs (about 68, 27), then the Mug (55, 27, y 6). When the target is on another floor, show an up or down arrow next to the distance.
- Fix (MAIN): keep `d_gym_crafts` (49, 17) shut. The buzzer opens only the Heavy Bay door and the shutter. An empty room behind an open door is a wrong turn.
- Fix (ART): put a tall, warm-lit STAIRS sign at the stairwell so it reads as a *weenie* from the gym door.

**P0-4. Stealth is explained in words and not shown.** *(L0.3, L0.6, SYS, DR#10, DR#11)*
- Fix A (MAIN + ART): draw Trevor's real cone on the floor in this level only: 14 m long, 100 degrees wide, pale yellow. Turn it orange while suspicion is rising and red on the "!" beat. This is the "training aid" the design already promised. Whether cones appear in Level 01 is the Director thread's decision.
- Fix B (MAIN): replace the chip `CROUCH TO HIDE` with `STAY OUT OF THE CONE`. If the player sprints in the hall, show `RUNNING IS LOUD` once and flash a ring 9 m wide at their feet.
- Fix C (MAIN): decide what crouch is for. Either make it silent (crouch hearing radius 0 m instead of 3 m) and add low cover it can hide behind, or stop prompting it. Do not teach a move that changes nothing. This is a cross-level rule, so agree it with the Director thread first.
- Fix D (MAIN): give Trevor a facing for his 3 s wait at (11, 17) so he looks north, away from the entry door. Guarantee the first 3 s after a hero's first entry are safe: if he would see the door, hold him at his far corner (5, 5) until the hero has been inside for 3 s.
- Fix E (MAIN): on Level 00, make alarm 1 cosmetic. Keep the bell and the pip. Set the range and speed multipliers to 1.0 so a caught player is not hunted by a faster Trevor. Clear the alarm on Time-Out release instead of after 20 s.
- Fix F (GPT): first time the "?" glyph shows, Brenda: "The question mark means he is thinking. It is rare. Enjoy it." First "!": no line, the catch joke covers it.

**P0-5. With friends, the fusion step likely cannot be done as instructed.** *(L0.2, L0.5, SYS; CHECK)*
- Fix A (MAIN): change step 6 goal to `Take both free samples (0/2)`. Each hero has two power slots (SYS), so any two players can then fuse. Then `Shrink, then use the vent`.
- Fix B (MAIN): if two heroes high-five without a Shrink and Stretch pair, play the existing `wrong_pair` line and show `FUSION NEEDS SHRINK + STRETCH`. No knock-out in this level.
- Fix C (MAIN): when one hero presses F within 2 m of another, show the partner `HIGH-FIVE! PRESS [F]` with a ring that drains over the window. In Level 00 only, widen the window from 0.6 s to 1.2 s.
- Fix D (MAIN): summon BUDDY after 20 s of failed attempts or 2 failed high-fives, not 45 s.

### P1: fix before calling Level 00 done

**P1-1. The getaway plant is never taught, and Level 01 opens with it.** *(L0.1, L0.4, L1.2, DR#4)*
The fire exit at (67, 35) is 6 to 8.5 m from the spawn cells (ESTIMATE). The cone prop works today.
- Fix (MAIN): make "Wedge the fire exit" the first interaction of the level (see beat 1 in section d). Hold 1.5 s. Keep the 12 s override as the safety net.
- Fix (GPT): Brenda on wedge: "Fire exits must be kept clear. Thank you for blocking that one."

**P1-2. Ping and revive are never taught. Rescue teaches the wrong input.** *(L0.5, L1.5, SYS, DR#5)*
Ping works on Trevor today and sets a `pinged_trevor` flag, but no step uses it. Unhooking a teammate here is instant. Level 01 revive and cell rescue are both 2.0 s holds.
- Fix A (MAIN): add a ping beat at the sneak hall door: goal `Mark Trevor for your crew`, chip `PING` with the key cap. Success outlines him for 6 s and lights his floor cone.
- Fix B (MAIN): set the Time-Out rope hold to 2.0 s with prompt `Hold to free your teammate`, to match Level 01.
- Fix C (MAIN): put a knocked-out BUDDY in the empty trust room. The lab door opens when any hero revives it (hold 2.0 s). This gives the room a job, teaches revive to solo players too, and introduces BUDDY before the fusion.

**P1-3. Steps 6 to 8 complete for everyone when one player does them.** *(L0.2, L0.5, L0.9)*
- Fix (MAIN): keep the doors shared so nobody waits. Add a personal goal line that stays until each player has done it once: `Your turn: use SHRINK` and `Your turn: high-five someone`. Never block the group. Stamp the certificate with what each player did ("SHRANK: YES. FUSED: NO.").

**P1-4. Powers can silently refuse a press.** *(SYS, inferred there)*
- Fix (MAIN): send the early toggle-off to the host, or show the cooldown ring and a "not ready" tick on a rejected press. In this level, show `RECHARGING` on the first rejected press.

**P1-5. Step 1's goal names something you do not reach, and looking is not taught.** *(L0.2, L0.6)*
- Fix (MAIN): goal `Look around, then walk to the cone`. Complete on arrival within 2 m of the cone, not on 5 m in any direction. Chip `LOOK` (mouse) for the first 3 s, then `MOVE`.

**P1-6. First power arrives after five steps without one.** *(L0.2, pacing)*
This is a superhero game and the first minutes are a car park. Do not reorder (movement first is correct). Instead shorten the wait and promise the reward.
- Fix (ART): a lit SHRINK sample poster visible through the reception window from the badge door.
- Fix (GPT): Brenda at the badge door: "Free samples inside. Limit one. We both know you will take two."
- Fix (MAIN): move the spawn or the barrier so the car park walk is under 40 m. It is about 57 m today (ESTIMATE).

**P1-7. Quick chat here does not match Level 01.** *(L0.5, L1.5)*
Tutorial lines: "Looks clear!", "Sorry!", "Need a hand!", "Over here!". Level 01 has six different lines, including "High-five me!" and "Help, revive me!".
- Fix (MAIN): use the Level 01 list. Map BUDDY's summon to "High-five me!".

### P2: polish

- **P2-1. Cold open skips on any key.** Ignore input for the first 1.0 s, then require holding one named key. Show `Hold [Space] to skip`. (MAIN) *(L0.6)*
- **P2-2. Colour language.** Vent button and buzzer markers are red. Make every "go here" object gold. Keep red for danger only. Label the Time-Out rope `PULL TO FREE`. (ART) *(L0.7)*
- **P2-3. No *juice* on the first power or the fusion.** No hit-stop, no wind-up (SYS). Add a 0.3 s crouch-and-glow before the rocket launch and a 120 ms hit-stop when the hero hits the buzzer (VISION already asks for 120 ms, SYS). Confetti and a horn stab on the buzzer. (MAIN + ART, timing agreed with Director thread)
- **P2-4. Stretch is unexplained.** If Fix P0-5A lands, this is solved. If not, hide the Stretch dispenser. (MAIN) *(L0.2)*
- **P2-5. Shrunk heroes get stomped at the vent.** Turn off the stand-on knock-out within 3 m of the vent button in this level. (MAIN) *(SYS)*
- **P2-6. The Mug carry teaches "one person carries".** Level 01's prize is slow solo (3.0 m/s) and wants two carriers (L1.2). On the certificate screen add one line: "Next time the loot is heavier. Bring a friend." (GPT)
- **P2-7. Mug no-sprint only applies at normal size** (L0.4). Apply it at any size so the rule is one rule. (MAIN)
- **P2-8. Stale documents.** The level md and JSON still describe 18 steps, an intercom, levers, Doug, Carl and Steve (L0.9, DR#1 to DR#10). Mark them superseded at the top so no thread builds from them. (MAIN)
- **P2-9. No data on where people stall.** Log step enter and step complete times per player, plus boom gate misses, catches and rescue-ladder triggers. Add Level 00 to the bot harness. (MAIN) *(L0.9)*

---

## (d) Proposed ideal order: 8 beats

One new idea per beat. Each beat is done with the hands, not read. Positions are today's, so the map does not need rebuilding.

| # | Beat and mechanic | Taught by doing | Success feedback | Failure feedback |
|---|---|---|---|---|
| 1 | **Wedge the exit.** Look, move, hold to interact. | Cone glows 6 to 8 m from spawn at the fire exit (67, 35). Hold 1.5 s. | Cone thunks in, door props open, gold tick. Brenda's fire exit line. | No fail. After 10 s the cone pulses and chimes. |
| 2 | **Hop and sprint.** Jump, then sprint. | Barrier at x 49, then the boom gate lane with a painted start line and lamp countdown. Ends at the badge door, a second hold-to-interact for practice. | Gate arm whips past behind you, whoosh, speed lines. | Gate shuts with a clang, Brenda's "Too slow" line, chip pulses. Third try: gate lifts but goal stays until you sprint. |
| 3 | **Mark Trevor.** Ping. | At the sneak hall door. Goal `Mark Trevor for your crew`. | Trevor outlined for 6 s, his floor cone lights up, crew hears a ping. | After 10 s the key cap pulses. After 25 s the game pings him for you and says so. |
| 4 | **Slip past Trevor.** Sight and noise. | Cross 20 m of hall around the crate island to the east door (15, 7). | Door chime, Brenda: "Trevor saw nothing. Trevor is doing great." | Cone goes orange, "?" then "!", caught, Time-Out for 5 s. A teammate frees you with a 2 s hold. Alarm does not make him faster. |
| 5 | **Pick BUDDY up.** Revive. | Trust room. BUDDY is face down. Hold 2 s. | BUDDY pops up, thumbs up, lab door opens. BUDDY intro line. | No fail. The prompt is the only thing in the room. |
| 6 | **Free samples.** First power. | Take both samples. Shrink, press the vent button within 12 s. | Big shrink pop, squeaky voice, vent clatters, gym door opens. | Timer runs out: you grow back with a boing, `RECHARGING` ring for 6 s, try again. |
| 7 | **High-five.** Fusion. | Rocket pad at (31, 19). F with BUDDY or a teammate. Ring shows the timing. | 0.3 s wind-up, launch, 120 ms hit-stop on the buzzer 10 m up, confetti, one door opens. | Wrong pair: line and `FUSION NEEDS SHRINK + STRETCH`. Bad timing: hands miss, slapstick wobble, no knock-out here. |
| 8 | **Take the Mug and run.** Carry and getaway. | Follow routed waypoints up the stairs. Lift the Mug. Walk it out the wedged fire exit. | Party horn, collapse, `HEAVY! NO SPRINT` chip, out the door, certificate. | Timer ends: "And that is what failure feels like." Reset to the office in 2.5 s. Exit not wedged: 12 s override, as now. |

Why this order: beats 1 and 2 are pure movement in a safe yard. Beat 3 gives the player a tool before the threat. Beat 4 is the first real risk, with a soft fail. Beat 5 is a breather (*tension and release*). Beats 6 and 7 are the reward. Beat 8 pays off the cone from beat 1, which is exactly the plan-then-escape shape of Level 01.

Expected length: 5 to 7 minutes for a first-timer (ESTIMATE). Do not go longer.

---

## (e) Lost player rescue

**What counts as "no progress".** The step has not changed, and the player has not moved 3 m closer to the current waypoint. The clock resets when either happens. It runs per player, not per group. The whole ladder repeats every 45 s and never locks anyone out.

| After | What the game does | Cost to the player |
|---|---|---|
| **10 s** | Waypoint pulses twice and chimes softly. The hint chip comes back with its key cap. The goal line flashes gold once. No voice. | None. Most players will not notice they were helped. |
| **25 s** | A gold dotted trail draws along the floor from the player's feet to the target, through doors, for 15 s. Brenda says a **plain instruction** line (table below), not a joke. The waypoint shows an up or down arrow if the target is on another floor. | None. |
| **45 s** | The game does the hard part for them, in the fiction. Then the chip offers `Hold [H]: take me there`, which walks or teleports the hero to the start of the next step. | The step is not ticked on their certificate. Nothing else. |

Per-step lines and assists (GPT writes final wording, MAIN wires triggers):

| Step | 25 s plain line | 45 s assist |
|---|---|---|
| Wedge / walk | "Walk to the orange cone and hold the button." | Cone wedges itself. "Maintenance got it." |
| Jump | "Run at the barrier and press jump." | Barrier arm drops flat. |
| Sprint | "Hold sprint the whole way down the lane." | Gate stays up (exists today after 2 misses). |
| Badge | "Stand at the gold reader and hold the button." | Door buzzes open. |
| Ping | "Aim at Trevor and press ping." | Game pings him. "Like that." |
| Sneak | "Wait until he walks away. Then go behind the crates." | Trevor "takes his break": faces the far wall for 20 s. |
| Revive | "Hold the button on BUDDY." | BUDDY gets up alone. |
| Sample / vent | "Take the sample. Press your power key. Walk to the small vent." | Vent opens. |
| Fusion | "Stand next to BUDDY and press high-five." | BUDDY walks to the player and high-fives (BUDDY summon exists today at 45 s). |
| Mug | "Go up the stairs. The Mug is on the desk." | Trail stays on until the Mug is lifted. |
| Getaway | "Carry the Mug down the stairs and out the fire exit." | Fire exit override (exists today at 12 s). |

Two more rules:
- **Being caught is progress.** A catch resets the clock and counts as a lesson, so the sneak assist only triggers on standing still or on 3 catches.
- **Menu rescue.** Pause menu gets `Show me where to go`, which fires the 25 s tier at once. A non-developer will look in the menu before anywhere else.

---

## (f) Eight questions for real playtesters

Ask these right after the certificate, before any discussion. Watch for 1 and 2 during play as well.

1. Was there a moment you pressed a key and nothing happened? Which key, and where were you?
2. Was there a moment you did not know where to go? What did you do next?
3. Without looking: which key makes you run fast? When can you not use it?
4. How does Trevor spot you? Draw what he can see on this piece of paper.
5. What did the first power do, and what did you use it for?
6. How do you do a fusion? What do you and your partner each need?
7. If a teammate goes down in the next level, what do you do? How do you point something out to your crew?
8. Why did you wedge the fire exit? What do you think you will be asked to do first in the next level?

Scoring: a player who gets 3 through 8 right has been taught. Any "yes" on 1 or 2 is a bug, not a player mistake.

---

## Fact check

I checked each number and name above against the two digests once after writing.
- Coordinates, speeds, timers, prompts and Brenda lines are copied from L0.1 to L0.8 and SYS.
- Distances and times marked ESTIMATE are my arithmetic from those coordinates and speeds. The suspicion figure in step 5 assumes a straight-line falloff between the two digest values.
- Three claims are marked CHECK because the digests do not settle them: whether a Shrink and Shrink pair can fuse, whether the waypoint is a straight line to an upper-floor target, and which way Trevor faces while he waits.
- The digests disagree on the sprint FOV kick (7 degrees in L0.8, 8 in SYS) and on cold open length (3 x 4.5 s in L0.6, 15 s in SYS). I quoted both.
- The cone's exact position, the vent button's position and the getaway waypoint target are not in the digests. I gave no numbers for them.
- `docs/design/DIRECTOR_PLAN.md` did not exist when this was written, so cross-thread items are flagged in the text instead of matched to it.
