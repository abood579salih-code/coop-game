# CAPERS: project context (handoff)

Everything a new Claude Code session needs to continue this game design work.

## Who / how to work
- The user is designing a co-op heist game and shares ideas with friends.
- They want **real creativity**, not their examples taken literally. Brainstorm properly: diverge, evaluate, converge. Borrow ideas from thief and non-thief games.
- They want **subagents used for heavy work** (building PDFs, long docs) to save tokens.
- They like short, punchy, friend-readable output.

## Game: CAPERS (working title)
"Caper = heist. Cape = hero." A **1–4 player co-op superhero heist roguelite**.

**Pitch:** Heroes had their powers confiscated by a supervillain. Cruise across the city to his lair, break in, steal powers from his vault (anyone's, not just yours), fuse them, rescue whoever he's holding, and survive the getaway before and after he comes home.

**Core rule:** *What you do on the way in decides how you get out.*

**Design pillars:** moving feels great; every tool has a quiet and a loud use; nobody sees everything (talking wins); going loud isn't failing; every run makes a story.

**How we got here:** the first concept was "Vaultbreakers" (human thieves with elemental gadgets, inspired by Gunfire Reborn's elements, encryption and checkpoints). A proper brainstorm (14 pitches, scored) picked **Capers** as the frame, absorbing "The Package" (rescue a person with a personality) and "The Big Guy" (stacked disguise) as features.

### Act 1: The Ride In (must be FUN)
- The city is a playground: rooftop runs, gliding, Stretch-slingshotting teammates, riding a giant teammate.
- **Heromobile:** co-op driving. One steers, one does pedals, one works the gadget/boost, one rides the roof using powers. Upgraded at HQ.
- **Street Heroics:** optional quick good deeds that raise City Opinion and earn Juice and tips.
- **Secret Identity:** civilian clothes. Fans or paparazzi can blow your cover, which brings the villain home sooner.
- **Prep stops:** costume shop (henchman uniform), park-bench informant, blueprints.
- **Plant the Escape:** park a getaway car, rig a zipline, bribe the bridge operator, doodle a door in an alley.
- **Entry choice:** front door as the Big Guy, roof, sewer, pizza boxes, human cannonball.
- An Express Route lets experienced players skip ahead.

### Act 2: The Caper
- **Powers are the loot.** Each hero has 1 innate trait + 2 stolen-power slots, which change every run.
- **Powers (with quirks):**
  - Phase (drops what you hold)
  - Shrink (voice pitches up, can be stepped on)
  - Grow (loud, doesn't fit through doors)
  - Stretch (limbs tangle)
  - Swap (keeps momentum)
  - Throw Voice (real voice chat comes out of objects)
  - Possess (body left behind)
  - Rewind (echo triggers alarms)
  - Doodle (drawn objects are real for 10 s, for guards too)
  - Speed (can't stop)
  - Gravity (loot falls up)
  - Copycat (copies quirks too)
- **Fusions** (high-five two powers together; ~40 to discover):
  - Pocket Rocket (Shrink+Stretch)
  - Puppet Show (Possess+Throw Voice)
  - The Big Door (Doodle+Grow)
  - Elevator (Grow+Phase)
  - Echo Army (Rewind+Speed)
  - Upside-Down Heist (Swap+Gravity)
- **The Big Guy** (signature mechanic): up to 4 heroes stack in a henchman suit.
  - Legs: walks, can't see.
  - Arms: keycards and handshakes.
  - Head: talks to guards.
  - Hat: sees over crowds and directs.
  - When players disagree, the suit wobbles and suspicion rises.
- **The villain comes home:**
  - A Villain ETA clock runs while he's at a gala (visible on the lair TVs). Stall him with side jobs.
  - Once home, he's an unbeatable roaming boss.
  - Getting caught starts the **Monologue**: flatter him to keep him talking while the team finishes.
- **Missions:**
  - Heist.
  - Rescue "the Package": a scientist, a sleepwalking mayor, a livestreaming influencer, a defecting henchman, a heavy baby kaiju.
  - Sabotage (optional doomsday device).
- **Villains and lairs:**

  | Villain | Lair twist | Vault puzzle |
  |---|---|---|
  | Madame Minute | Rooms at different time speeds | Opens at midnight in its own time zone |
  | The Gardener | A living plant that regrows into new layouts | Grow the vine key without waking the flytrap |
  | Count Mirror | Half the lair is a mirror world; guards live in reflections | Do every step in mirror image |
  | Leviathan | Built on a sleeping kaiju; waking it tilts the level | Vault in the stomach, acid rising |
  | The Collector | Keeps everything in display cases, heroes included | Home of most rescue missions |
  | The Mime | Total silence, pings and emotes only | Charades |

  Beaten villains return with counter-upgrades.
- **Escape-room teamwork:** split-knowledge puzzles, the Hat directing the Big Guy, the Telepath, voice powers.

### Act 3: The Getaway (must be INTENSE)
- **Lair Collapse:** self-destruct countdown; rooms flood, floors crumble, the route rebuilds itself.
- **The villain uses every power you didn't steal.** Greed is strategic.
- **Unstable powers:** stolen powers surge and swap every 30 seconds.
- **Physical loot and the Package slow you down.** "Drop the gold or leave the scientist?"
- **Three stages:** collapsing lair → city chase (henchmen, police, war machine) → extraction.
- **Planted escape tools pay off.** City Opinion decides whether civilians help you or police treat you as criminals.
- **Last Stand:** one hero holds the door and gets captured, which unlocks next run's rescue mission.
- **Generated newspaper front page** recaps the run.

### Other systems
- **Downed players** go into the villain's display jar and control his pet (cat, goldfish or robot vacuum). Teammates smash the jar to revive them.
- **Phone Booth checkpoint** (bigger on the inside), between floors:
  - swap powers
  - level them up with Juice
  - remove a quirk
  - take a cursed power
  - practice fusions
- **HQ under a laundromat:**
  - Rescued heroes join the roster, e.g. Telepath (sees all views, can't touch), Brute (no stolen powers, carries anything), Twins (one player controls two bodies).
  - Heromobile upgrades.
  - Rogues Gallery of beaten villains.
- **Modes and extras:**
  - Hench (play as minions)
  - Small Hours (all-Shrink mode)
  - Heist Heist (PvPvE)
  - Return Policy (reverse heists)

### Finding things (added after the PDF; NOT in capers.pdf yet)
**You're searching for:** stolen powers (mostly in the vault, some scattered), the Package, loot, and the optional doomsday device.

**How you find them:**
- **Before the lair:** informant tip, blueprints (layout only), tips from people you helped.
- **Inside the lair:**
  - The villain's ego: his best stuff sits where he can show it off.
  - **Power hum:** hot-and-cold tracking, with a different sound per power.
  - Telepath reads guards' thoughts.
  - Throw Voice eavesdropping.
  - Possess to search a guard's pockets and memories.
  - Clues for codes (sticky notes, diary, family photos).
  - The Package calls for help, or posts its location online.

**Villain traits (Phasmophobia-inspired, agreed as an ADD-ON layer, not a replacement):**
- You know which villain it is, but he rolls random **traits** each run: Paranoid, Night owl, Show-off, Pet lover, Vain, Insomniac (immune to the Monologue).
- Traits are discovered with the finding tools above and logged in a Villain Journal.
- The informant reveals one trait for free.
- Keep detection fast ("wait, look at this!" moments), never slow note-reading.
- Optional: you can play blind.

## Build first (vertical slice)
Prototype the riskiest fun first:
1. 6 powers + 3 fusions in a gray-box room.
2. The Big Guy.
3. The Ride In → Getaway payoff: plant one escape route, then use it under a collapse timer.

If friends are laughing and shouting within a week of testing, the game works. No engine has been chosen yet (Unreal, Unity, Godot are all options; 4-player netcode matters).

## Files
- `capers.pdf` / `capers.html`: current 5-page friend pitch. Built with headless Edge print-to-PDF; Python and Node aren't installed.
- `vaultbreakers.pdf` / `vaultbreakers.html`: the old first concept, kept for reference.

## Open next steps
- Add the "Finding things" + villain traits section to the PDF.
- Choose an engine and start the vertical slice.
