# Glossary: game design words used in these reviews

Written for someone who does not build games. Each entry is two lines: what it means, then why it matters or an example from CAPERS.

## Guiding the player

**Weenie**
A big, eye-catching landmark you can see from far away that pulls you toward it. The word comes from theme park design.
Example: a tall lit STAIRS sign you can spot from across the gym.

**Breadcrumb**
A small clue that leads you one step further, like a trail of coins or lights.
Many breadcrumbs in a row make a path without any text telling you where to go.

**Wayfinding**
Everything that helps you work out where you are and where to go next: signs, lights, shapes, arrows.
When a player says "I felt lost", wayfinding failed.

**Waypoint**
The floating marker on screen that points at your current goal, often with a distance.
It is a crutch. Good levels need it less.

**Landmark**
A unique object or room you remember and steer by, like the statue in Level 01.
Without landmarks every corridor looks the same.

**Sightline**
What you can see from where you are standing.
Designers shape sightlines so the next goal is visible at the moment you need it.

**Leading line**
A line in the scene (a carpet, a row of lamps, a painted stripe) that your eye follows toward the goal.
It steers players without them noticing.

**Funnel**
A space shaped so there is really only one way to go, such as a fenced strip.
Useful in the first minute, when a new player should not be able to get lost.

**Dead space**
A room or area with nothing to do and no reason to be there.
It wastes time and makes players wonder if they missed something.

**Critical path**
The shortest route a player must take to finish the level. Also called the golden path.
Everything on it must be obvious. Extras can be hidden off to the side.

**Gating**
Blocking progress until the player does something: finds a key, uses a power, presses a button.
A hard gate stops everyone. A soft gate only slows or nudges.

**Backtracking**
Having to walk back through places you have already been.
A little is fine when the place has changed. A lot feels like a chore.

## Teaching the player

**Onboarding**
How a game teaches a brand-new player to play. Also called the first-time user experience, or FTUE.
If onboarding fails, most people quit before seeing the good part.

**Teach by doing**
The player learns a move by performing it in a safe spot, not by reading about it.
Example: a low barrier teaches jump better than a sentence does.

**Affordance**
The way an object's look tells you what you can do with it. A handle says "pull".
A glowing canister on a stand says "take me". A flat grey box says nothing.

**Diegetic**
Something that exists inside the game world, not on top of the screen.
A painted arrow on the floor is diegetic. A pop-up text box is not.

**Prompt**
A short on-screen instruction tied to an action, such as "Hold E to scan".
Good prompts show the key, use three or four words, and vanish once you have done it.

**Hint chip**
The small tag on the HUD that shows one key and a few words, such as "HOLD TO SPRINT".
CAPERS shows one at a time.

**Text wall**
A big block of instructions the player is expected to read.
Almost nobody reads them. Break the idea into small actions instead.

**Failure that teaches**
A mistake that shows you clearly what went wrong and lets you try again quickly.
The Time-Out Corner is a good one: you see who caught you, wait 5 seconds, and go again.

**Soft fail**
Failing costs you a few seconds, not the whole level.
Tutorials should only have soft fails.

**Failure spiral**
When failing makes the next attempt harder, so you fail again.
Example: getting caught makes the guard faster. Bad in a tutorial.

**Rescue ladder**
A set of steps the game takes to help a stuck player, getting stronger the longer they are stuck.
Example: pulse the marker at 10 seconds, draw a trail at 25, do it for them at 45.

**Trigger**
The invisible rule that makes something happen, such as "when the player crosses this line, start the timer".
Many tutorial bugs are triggers firing too early.

## Rhythm and structure

**Beat**
One small moment or step in the experience: learn to jump, meet the guard, grab the prize.
Tutorials are built as a list of beats.

**Beat map**
The list of all beats in order, with how intense each one is.
It lets you see at a glance if the level is all action or all waiting.

**Pacing**
How fast new things arrive and how busy the player is from minute to minute.
Too slow is boring. Too fast is confusing.

**Tension and release**
Building pressure (a guard is near, a timer is running), then letting the player breathe.
The breather is what makes the next tense moment land.

**Setpiece**
A big, memorable, one-off moment, such as the building collapsing while you run out with the prize.
Usually the thing players tell their friends about.

**Safe room**
A place where nothing can hurt you, so you can rest, regroup or learn.
The tutorial car park is one.

**Core loop**
The few actions you repeat for the whole game. In CAPERS: sneak in, grab powers, steal the prize, escape.
A tutorial should let you do one small lap of it.

**Difficulty spike**
A sudden jump in how hard the game is.
Usually an accident, and a common reason new players stop.

## Feel and feedback

**Feedback**
What the game shows or plays to tell you your action worked, or did not.
A key press with no feedback feels broken, even when the code is right.

**Juice**
The extra sparkle on an action: screen shake, sound, flashes, bouncy motion.
It does not change the rules. It makes the same rules feel great.

**Hit-stop**
Freezing the action for a split second on a big impact, around a tenth of a second.
It makes hits feel heavy. CAPERS does not have it yet.

**Anticipation**
A short wind-up before an action, like crouching before a jump.
It makes the action readable and satisfying. Also called a wind-up.

**Telegraphing**
Warning the player before something dangerous happens, such as a guard's "?" before the "!".
A fair game telegraphs. An unfair one surprises you.

**Readability**
How quickly you can understand what is on screen: who sees you, what is dangerous, what you can use.
Stealth games live or die on this.

**Vision cone**
The wedge-shaped area in front of a guard where he can see you. In CAPERS it is 14 m long and 100 degrees wide.
Some games draw it on the floor so players can read it.

**Glyph**
A small symbol over a character's head, such as "?" or "!", showing what they are thinking.
A cheap, clear way to telegraph.

**Bark**
A short spoken line from a guard or character reacting to events ("Who's there?").
Barks tell you what the AI is doing without a menu.

**Cooldown**
The wait before you can use a power again.
It needs a visible timer, or a press during the wait feels like a broken key.

**HUD**
Heads-up display: the information drawn over the game, such as the goal line, alarm pips and crew list.
Less is better, as long as nothing vital is missing.

## Co-op

**Ping**
Pointing at something so a marker shows up for your whole team.
It replaces talking, which matters when playing online with no microphone.

**Quick chat**
A short menu of ready-made lines such as "Over here!" or "Help, revive me!".
Same purpose as ping, for feelings and requests.

**Revive**
Getting a knocked-out teammate back on their feet, in CAPERS by holding a key on them for 2 seconds.
It is the heart of co-op: your mistake becomes someone else's hero moment.

**Fusion**
The CAPERS move where two heroes high-five to combine their powers into a bigger one.
It needs two players, the right pair of powers, and good timing.

**Carry player**
One skilled player who does everything while the others follow.
Tutorials must make sure the followers still learn.

**Scaling**
Changing the game to fit the number of players: timers, guard counts, helper characters.
Example: a solo player gets BUDDY and 10 extra seconds.

## Process words

**Playtest**
Watching real people play without helping them, then asking what happened.
The only real proof that a tutorial works.

**Greybox**
A level built from plain blocks with no art, to test layout and timing first.
Cheap to change, so problems get fixed before artists spend time.

**P0, P1, P2**
Priority labels. P0 must be fixed now. P1 should be fixed before release. P2 is polish.
They stop a long list from being treated as all equally urgent.

**Owner tag**
A label saying which team or thread should do a fix: MAIN (core code), ART, or GPT.
It keeps two threads from doing the same job.

**MECE**
"Mutually exclusive, collectively exhaustive": a list where nothing overlaps and nothing is missing.
Used when splitting work between threads so no task is done twice or dropped.
