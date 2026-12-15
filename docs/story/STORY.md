# CAPERS: Story

The story bible. Lines for the game live in [`data/`](data/) and are printed in full in [`SCRIPT.md`](SCRIPT.md). Tone: Saturday-morning cartoon meets heist movie. Villains are ridiculous, never cruel. Nobody dies; the worst fate in this world is being put in a display case with a plaque that says "slight wear".

## The premise: the Coat Check Incident

At the Hero of the Year awards, the venue asked every hero to check their powers at the coat check, "for safety". They did. The ticket said, in small print, that items left over thirty days become the property of the management.

The management was **The Collector**. On day thirty-one he put the powers on display in his museum and lent the spares to five friends.

That is why this is a heist game and not a rescue-the-city game. The heroes can't call the police, because he has the paperwork. To get their own powers back they have to steal them, and the newspaper is not sure whose side it is on (this is what City Opinion measures).

The player team is **the Capers**, the third-best hero team in Port Sunday. Their base is under the Soap Opera Laundromat; the entrance is dryer six. **Auntie Static**, a retired sidekick who owns the laundromat, briefs every run. **Benchley**, a man on a park bench, supplies one tip per run and asks you not to say who told you.

## The real villain: the silent partner

The game has six villains but one plot, and the person behind it is the last one you meet.

**The Mime** was the attendant at the coat check. He handed every hero a ticket and held out his hat for a tip that never came. He also lives above the laundromat, the loudest address in the city, and has filed four hundred noise complaints. All of them are blank.

So he gave five villains a parcel each "to hold for a friend". Each parcel is the Centerpiece of that villain's vault. None of the five knows what theirs does, which is why Level 01 never explains the Collector's plan for the snow globe: he doesn't have one.

| Run | Villain | Centerpiece | What it really is |
|---|---|---|---|
| 1 | The Collector | The Snow Globe (tiny model of the city) | The dome |
| 2 | The Gardener | The Quiet Lily | Eats sound |
| 3 | Count Mirror | The Echoless Mirror | Bounces sound away |
| 4 | Madame Minute | The Pause (a stopwatch with one button) | The switch |
| 5 | Leviathan | The Foghorn Pearl | The power source |

Put together they make **the Big Shush**, which puts the whole city on mute. The heroes do the Mime's work for him: they steal all five pieces and store them in one dryer, directly under his flat.

**He is in every level.** In each of the first five lairs the Mime is somewhere in plain sight, standing still (a street statue, a garden gnome, a reflection, a "frozen" man, a boardwalk act). His hat is always on the ground. Players who notice can tip it. This costs the code one prop and one interact per level and gives sharp-eyed friends something to shout about on a second playthrough.

## The arc, run by run

Every run has the same clean shape for the story: a briefing, one rescue, one Centerpiece, one receipt pointing at the next villain. Villain bios are below; the full briefing scripts are in `SCRIPT.md`.

1. **Opening Night (The Collector).** The heroes learn the rules of their new life as thieves. They free Madge Hush from case 14 and steal the snow globe. Twist at the debrief: he kept receipts, and five friends have the rest.
2. **Garden Party (The Gardener).** The first "lair that fights back". They trade a plant for Big Dolores. The Collector returns in the newspaper, suing them. Auntie Static notices the lily eats sound.
3. **Second Look (Count Mirror).** The team is split across the glass, so nobody sees everything. They free the Twins. Three gadgets now, all "held for a friend", and nobody will say whose.
4. **Fashionably Late (Madame Minute).** The Villain ETA clock is the star. They free Dr. Hiccup. Benchley reports a mime watching the laundromat. Nobody worries.
5. **Let Sleeping Kaiju Lie (Leviathan).** The big one: everything tilts. They free Moth Mom and can return the baby kaiju Pebble to its dad. All powers are home.
6. **Quiet Night In (The Mime), secret.** The city is muted, the briefing is on cards, and the vault is charades.

## Villains

Each villain is one joke with a real feeling under it. Each has a **weak spot** that the Monologue flattery leans on. Lines are in `data/villains.json`.

### The Collector (Cornelius P. Mint)
*Owns one of everything. Two, in case of scratches.*
A curator whose mother threw away his sticker collection when he was six. He has been trying to complete the set ever since, and the set is now "everything". He never uses the powers he took, because using things lowers the resale value. He talks like a museum audio guide and worries that a loose hero will crease.
**Weak spot:** praise the plaques. **When he returns:** he has insured everything and sues you on page six, which he bought.

### The Gardener (Basil Thistlewood)
*Killed forty-one houseplants. The forty-second is in charge now.*
A gentle, apologetic man who fed a dying fern one drop of stolen Grow. The fern is now Petunia: his house, his hedge and his boss. He takes the credit and she redecorates hourly; he hasn't found his bedroom since March.
**Weak spot:** call anything "lush". **When he returns:** he has finally read a gardening book, and highlighted you in the chapter on pests.

### Count Mirror (and his reflection)
*Ten thousand mirrors, one opinion, and they don't even share it.*
A lonely count who made his first friend in the back of a spoon. His reflection has grown its own personality and better judgement, and heckles him mid-monologue. They are a double act that only one of them enjoys.
**Weak spot:** compliment him, then the reflection, or it sulks and warns him. **When they return:** they have made up and are in couples polishing.

### Madame Minute (Wilhelmina Minute)
*Born eleven days late. Has been apologising to calendars ever since.*
The most punctual woman alive, in a house where no two rooms agree on the time. She runs her evening from an agenda; your capture is item eight and your doom is item nine. She is always late home because the gala always runs late, and this makes her furious.
**Weak spot:** admire the clocks, say "prompt". **When she returns:** she has installed a snooze button, on you.

### Leviathan ("Admiral" Barnaby Brine)
*Small man, enormous hat, built a lair on someone else's sea monster.*
A self-taught admiral who gets seasick in the bath. He found a kaiju asleep in the bay and built forty rooms and a gift shop on it. The kaiju is called Gerald and knows nothing about it. Barnaby is terrified of waking him and whispers whenever he is near the floor.
**Weak spot:** salute; praise the hat. **Defeat:** Gerald wakes up, collects his kid, and walks out to sea wearing the ballroom.

### The Mime
*The silent partner. Literally.*
Not evil, just tired, and owed a tip. He never speaks; every one of his "lines" is a caption for something he acts out, and his Monologue is a game of charades about his own backstory. He is flattered by applause emotes, not words. He says two words in the whole game, at the very end.

## Heroes

Bios and quotes are in `data/heroes.json`. Traits come from `docs/progression/data/meta_hq.json`, which wins if the two ever disagree.

**The starting four** are callsigns for the four player colours. They are flavour only and add no mechanics.

| Hero | In one line |
|---|---|
| Captain Okay | The leader. Honest about his limits. Every speech ends in "probably". |
| The Understudy | Learned everyone else's moves in case they called in sick. They never did. |
| Receipts | The team accountant. Kept the ticket stubs, which is the only proof the powers were theirs. |
| Nightlight | A stealth hero who is scared of the dark. |

**The rescued roster** (one per villain, plus one from Last Stands):

| Hero | Found | In one line |
|---|---|---|
| Madge Hush, the Telepath | Collector, case 14 | Retired librarian who hears everyone's thoughts and wishes they'd think more quietly. |
| Big Dolores, the Brute | Gardener, compost chamber | Lunch lady turned piano mover. Never had a power, never needed one. |
| Mo and Jo, the Twins | Count Mirror, one mirror | Two bodies, one health bar, one argument about who is the reflection. |
| Dr. Hiccup | Madame Minute, slow room | Teleports three metres every time he hiccups. Do not startle him. |
| Moth Mom | Leviathan, lantern gallery | Packs snacks for four. Was not captured, just distracted by lamps for three weeks. |
| Sir Crumb the Crustless | Any Last Stand | Volunteers to hold the door before anyone asks. Leaves crumbs. Is never seen eating. |

**Side Packages** (the rotating rescue pool): Dr. Pilar Quibble (corrects your technique while you carry her), Mayor Winks (campaigns in his sleep), Trixie Livewire (livestreams the rescue with the location tag on), Henchman Gus (defecting, still salutes the guards) and Pebble (Gerald's kid, weighs a piano).

## Endings

| Ending | When | The last image |
|---|---|---|
| **Cake** | Beat Leviathan, but wiped during the last run | A party at the laundromat. Dryer six is turning by itself. One black beret in the lint trap. |
| **The Big Shush** | Beat all five with no wipe on the last run | Mid-party the sound cuts out. The Mime has been standing by dryer six the whole time. He shakes the snow globe and the city goes silent. Run 6 unlocks. |
| **Thank You** | Beat the Mime | The first sound back is a coin landing in his hat. He says "Thank you" and takes a job as the laundromat's doorman. Unlocks Encore (New Game Plus). |
| **Standing Ovation** (proposal) | Tipped his hat in all five cameos, then beat him | He recognises you, the charades vault is shorter, and he returns the snow globe with a tiny laundromat added to the tiny city. |

A wipe never ends the story. Auntie Static hands out the Participation Trophy (it is a sock) and the same villain is retried, as the progression rules already say.

## What this asks of the game

These are requests for the code and level threads, not things already built.

- One Mime prop with a tippable hat in each of levels 1 to 5, and a saved flag per level.
- Each level's vault prize uses the Centerpiece named above (Level 01 already has the snow globe).
- The Mime's Monologue shows captions instead of playing voice, and responds to applause emotes.
- Run 6 briefing shows cards and plays no voice or music.
- Count Mirror's lines that start with `REFLECTION:` come from the nearest mirror.

## Not in here on purpose

Guard barks, Big Guy Head lines, the flattery prompts players pick during the Monologue, newspaper headlines and quick-chat are GPT's writing pack (`gpt-tasks/tasks/005-writing-pack.md`). This folder only holds what the villains, the handler and the heroes say.
