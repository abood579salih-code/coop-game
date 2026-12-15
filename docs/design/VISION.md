# CAPERS: Vision (what makes it unforgettable)

Written 2026-12-15 by the overnight creative-director pass. This sits on top of `CAPERS_CONTEXT.md`, `DECISIONS.md`, `docs/story/STORY.md` and `docs/progression/PROGRESSION.md`. Where this doc proposes something new, it is a proposal: the person can strike any line.

## The test

Five years from now, four friends are in a group chat. Someone posts a screenshot of a newspaper front page: *"HEROES STEAL OWN POWERS BACK, DROP SNOW GLOBE TWICE"*. Everyone remembers that night. Someone hums four notes. Someone types "THE WOBBLE". That is the bar. Every feature below is judged by one question: **does it make a story the friends will retell, or a thing they will recognise years later?**

## What the build has today (review, 2026-12-15)

The bones are strong and unusually complete for one day of work: real 4-player netcode with interpolation, 6 powers and 3 fusions, the Big Guy, a guard AI, Level 01 as a playable loop with collapse and planted escapes, a comic UI theme, an original soundtrack, a controls pass, a story bible with a genuinely good twist (the Mime), and levels 00/02/03 waiting in PRs. Gadgets (vault code, keycards, display cases, zipline, ice-cream getaway truck) and the Level 01 story layer are built in PRs.

What is missing is everything **between and around** the runs. Today a run ends and you are back at a host/join form. There is no home, no memory of what happened, no reason the second night feels different from the first, and no single sound or image that *is* CAPERS. That is what makes games stick, and it is what this pass builds.

Gaps, worst first:
1. **No memory.** Nothing is saved. A run that made everyone scream leaves no trace.
2. **No home.** The laundromat HQ, Auntie Static, dryer six: all written, none playable.
3. **No signature sound.** Five good music cues, but no theme you could hum.
4. **Peak moments are not framed.** The high-five, the vault opening and the getaway happen at the same visual volume as opening a door.
5. **No end-of-night ritual.** Results are a number. Friends retell *who did what*, so the game should say who did what.
6. **No arc you can finish.** Five villains and four endings exist on paper only.

## The ten things people will remember

### 1. The theme: "CA-PERS!" (four notes)
One motif, four notes, the rhythm of the word *Ca-pers* twice: **short-LONG, short-LONG-up**. It must survive being whistled, played on a tuba, on ice-cream-truck chimes and on a music box. It appears everywhere, always re-orchestrated, never the same twice:
- Title screen: full brass band, swaggering.
- Laundromat HQ: Auntie Static hums it; the radio plays a lounge version.
- Big Guy: tuba and bassoon, waddling, wrong on purpose when the suit wobbles.
- High-five fusion: two-chord brass hit using the motif's first two notes.
- Vault opens: motif on choir and celesta, slowed.
- Getaway: full band at double tempo over the chase loop.
- **The ice-cream truck plays the theme as its jingle.** Escaping a collapsing museum to a tinny chime version of your own theme song is the single funniest sound cue in the game.
- Scrapbook: music box.
- The Big Shush ending: the theme cuts out mid-note. The silence is the moment.
- Final credits: everything at once.

### 2. The high-five
Fusion is a literal high-five. It is the one co-op ritual players will mime in real life, so it gets the biggest frame in the game: 120 ms freeze, camera punch, comic panel border snaps around both heroes, a "SLAP!" onomatopoeia, both player names and the fusion name on a title card, brass hit. Unknown combos get the same build-up and then both fall over, with a sad trombone. The fail must be as satisfying as the success.

### 3. The Wobble
The Big Guy already exists. What makes it legendary is that the game *notices*: suspicion rising plays the waddle theme out of tune, guards squint with a "?" that grows, and the end-of-run awards name the Legs player when the suit fell apart. "Who was legs?" should be a running joke.

### 4. The vault opening
The vault is the end of Act 2 and should feel like it. Half-second slow-motion, light pouring out, choir motif, a title card for the Centerpiece (*THE SNOW GLOBE. A tiny model of the city. Why does he have this?*) and then the alarm, the collapse, and the theme kicks into the chase at double tempo. Quiet, then a burst.

### 5. The getaway payoff
"What you do on the way in decides how you get out." When the planted escape pays off, the game says so out loud: a title card ("YOU PLANTED THIS!"), the truck jingle, a slow-motion jump into the truck if everyone makes it, and a hard cut to the newspaper. If someone is left behind, the last image is them waving from the steps as the roof comes down (they come back as next run's Package).

### 6. The newspaper and the Scrapbook (the nostalgia engine)
Every run ends on a generated front page from the *Port Sunday Gazette*: a headline built from what actually happened, a photo the game took at the best moment, the crew's names, and a sidebar of awards. Then it goes into **the Scrapbook**, which lives at HQ and is saved forever.

The game silently takes photos at highlight moments (high-fives, the vault opening, the Big Guy collapsing, a near miss, the escape, a wipe) and keeps the best three per run. Years later, the Scrapbook is the thing you open: dates, names, photos, headlines, who got which award. **This is the feature that makes the game a place you come back to.** It costs almost nothing to build and it is the most important item on this list.

### 7. The Caper Awards
End of every run, before the newspaper: each player gets one award from their actual stats, presented one by one like an awards show (with a brass sting each). Examples: *Butterfingers* (dropped the prize most), *Method Actor* (longest as the Big Guy's Head), *Professional Distraction* (most guard alerts that weren't caught), *Hi-Five Hero* (most fusions), *The Floor Is Lava* (fell the most), *Unseen* (never spotted), *Kept the Receipt* (carried the prize out). Awards are funny, never cruel, and every player always gets one. They go in the Scrapbook.

### 8. The laundromat (home)
The Soap Opera Laundromat is the menu. It's a warm, small, lived-in room, the opposite of the lairs:
- **Dryer six** is the "start run" button (you climb in).
- **Auntie Static** behind the counter, with one new line after every run.
- **The trophy shelf** fills with stolen Centerpieces, one per villain.
- **The Rogues Gallery** corkboard: villain mugshots get a red stamp when beaten.
- **The Scrapbook** on the folding table.
- **The roster**: rescued heroes hang around (Madge reading, Big Dolores folding laundry).
- **Fame** board and the HQ upgrade tree as a pinned diagram.
- A **coat hook with five empty tickets**, filling as powers come home.
Over a campaign the room visibly fills up. Coming back to a full laundromat in five years is the payoff.

### 9. The Mime
The best secret in the design. Keep it subtle: a still figure in every lair, a hat on the ground. No marker, no achievement popup, just a soft coin sound and a tiny tick on the coat-hook ticket. Friends who notice tell friends who didn't. The Big Shush ending is the one moment the game goes silent, and the final level is charades.

### 10. The ending credits
When a campaign ends, the credits roll over **your own Scrapbook photos**, run by run, with your crew names under the developer names, to a full-band arrangement of the theme. It turns a game's ending into the ending of *your* story with these people. This is the moment that leaves the impact.

## World identity: Port Sunday

- **Port Sunday** is a seaside city that feels like the Sunday comics: warm paper colours, halftone dots, bold ink outlines on UI, Bangers lettering. Every villain lair is a different "section" of the paper (the Collector is the arts page, the Gardener the garden column, Madame Minute the horoscopes, Leviathan the shipping news).
- **Tone:** Saturday-morning cartoon meets heist movie. Nobody dies; the worst fate is a display case labelled "slight wear". Villains are vain, never cruel. Jokes come from character, not references.
- **Palette rule:** lairs are cold and grand; the laundromat and the street are warm. Players' colours (red, gold, blue, green) are the only fully saturated colours on screen.

## Onboarding

Level 00 "Orientation Day" (PR #23) is the right idea: henchman training run by Brenda from Henchman Resources. Additions: a first-launch flow that goes **intro comic (60 s, skippable) → name your crew → Orientation Day → laundromat**, so a new friend is laughing within two minutes. The crew name is printed on every newspaper.

## Progression and rewards

Keep `PROGRESSION.md` (Fame, HQ tree, sideways unlocks, wipes never cost meta progress). The emotional rewards matter more than the numeric ones:
- Every run adds something **visible** to the laundromat (a Scrapbook page at minimum).
- Each villain beaten adds a Centerpiece to the shelf, a red stamp, and a hero to the roster.
- Firsts are celebrated once, forever: first fusion discovered, first Big Guy, first S rank, first Mime tip.
- Fusion discoveries fill a **Fusion Book** with the names of the two players who found each one ("discovered by Red & Gold, 15 Dec 2026").

## Endings

Keep the four endings in `STORY.md`. Every one ends at the laundromat, and every one is followed by the Scrapbook credits. A wipe on the last run gives "Cake", which is still a warm ending, never a game over.

## Prioritised backlog

P0 = makes the game memorable at all. P1 = makes it rich. P2 = polish and long tail. "Owner" is who should build it; new folders mean no other thread's files are touched.

Owners as of 2026-12-15 22:00Z. Four overnight threads split this list: **Make CAPERS memorable** (this doc's author: awards, signature co-op mechanics, design direction), **Compose CAPERS signature soundtrack** (theme and leitmotifs), **Craft CAPERS visual identity and big moments** (title screen, van intro, vault reveal, BUSTED/victory screens, moment framing), **Build CAPERS home base and keepsakes** (HQ hub, trophy room, Scrapbook, photo mode, cosmetics, save data).

| Pri | Item | Owner / folder | Wave |
|---|---|---|---|
| P0 | Save data: crew name, run history, Fame, villains beaten, rescued heroes, mime tips, fusions found, firsts, endings seen | home base thread | 1 |
| P0 | Scrapbook: auto photos at highlight moments, newspaper front page, saved run pages, viewer | home base thread | 1 |
| P0 | The CAPERS theme and its leitmotif family (title, HQ radio, Big Guy, fusion hit, vault, getaway, ice-cream chime, music box, credits) | soundtrack thread | 1 |
| P0 | Moment framing: freeze-frame, comic panel snap, onomatopoeia, title cards, vault reveal, BUSTED/victory screens | visual identity thread | 1 |
| P0 | Caper Awards: per-player run stats, award picker, awards-show presenter, data the newspaper and Scrapbook read | this thread, `game/awards/` | 1 |
| P0 | The Monologue: caught by the villain, the team picks flattery to keep him talking while the others finish | this thread, `game/monologue/` | 1 |
| P0 | Display jar: a downed hero goes into a jar and drives the villain's pet (cat, goldfish, robot vacuum) until a teammate smashes the jar | this thread, `game/jar/` | 1 |
| P1 | Phone Booth between floors: pick 1 of 3 perks, level a power, take a cursed power (data in `docs/progression/data`) | this thread, `game/phone_booth/` | 2 |
| P1 | Villain traits rolled per run, discovered in play, logged in a Villain Journal | this thread, `game/traits/` | 2 |
| P1 | Hook all of the above into runs (phase changes, fusion, prize grab, catches, escape, wipe) | main build thread (one-line hooks in each README) | after 1 |
| P1 | Laundromat HQ hub replacing the bare menu (dryer six, Auntie Static, shelf, Rogues Gallery, Scrapbook, roster) | home base thread | 2 |
| P1 | First-launch flow: intro comic "The Coat Check Incident", name your crew, then Orientation Day | visual identity thread (intro) + home base (crew name) | 2 |
| P1 | Campaign endings + Scrapbook credits roll | home base + soundtrack threads | 2 |
| P1 | Fusion Book (who discovered what, when) | home base thread | 2 |
| P1 | Ice-cream truck plays the theme chime | soundtrack thread hands gadgets owner (PR #24) one sound path | after 1 |
| P1 | Big Guy wobble plays the out-of-tune waddle theme | main thread, with the soundtrack thread's file | after 1 |
| P1 | Art: laundromat interior kit, Auntie Static, Centerpiece props, Mime, villain pets, display jar, intro comic panels, newspaper masthead | GPT, `gpt-tasks/tasks/` | queued |
| P2 | Photo mode | home base thread | 3 |
| P2 | Rescued heroes idle in HQ with one line each | home base thread | 3 |
| P2 | Encore (New Game Plus) and the Standing Ovation ending | later | 3 |

## Rules for the waves
- Each module lives in its own folder, works without the others, has a README with the exact hook lines, and has headless tests.
- No edits to `game/core`, `game/autoload`, `game/player`, `game/levels/level_01`, or networking. Hooks are handed to the owning threads.
- Saves live in `user://` and are versioned (`"version": 1`), so a save from today opens in five years.
