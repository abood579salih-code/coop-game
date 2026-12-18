# CAPERS combat, elements and cover (V2)

Owner: thread "Add elemental powers, combat and cover". Status: first playable (Ember + Tide, cover, shooting) in Level 1.

## Purpose and loop
Four-person crew robs the museum. Every player is an element. Loop per room: **scout, choose quiet or loud, pull the job, escape.**
- Quiet (default): crouch behind cover, lean/peek, slip past. Stealth detection unchanged.
- Loud: shoot or burn guards. Fights are fine but a fight raises guard alertness (fight noise alerts nearby guards), so loud has a clock.
- Heist stays the spine; combat is an option, never removal of stealth.

## Fable review changes (2026-12-18)
Adopted: no shared gun (each element's primary attack IS the gun); Tide = control not medic; no Z/X lean (use cover snap + RMB pop-out peek); first slice = Ember + Stone; counters soft not hard (works with 2 players); statuses do the work, not click-spam.
Proposed for the owner to approve (not done by this thread): hide pickup powers, fusions, awards, scrapbook, jar and collapse timer until the core is fun; text rules below.

## Controls
fire = LMB (element primary), aim/peek = RMB, element_1/2 = Q/R, crouch = Ctrl/C (near cover = snaps into cover), canister powers 1/2 = keys 1/2 (were LMB/RMB), drop_power = G (was Q).

## Cover and peek
Group "cover" (waist-high bodies). Crouch within 1 m of cover: in_cover (guards see you at 0.5x). Hold RMB while in cover: pop out to the side with the open edge (camera + body shift 0.7 m, tighter zoom) and aim; release returns. Replicated as `lean` float for other players.

## Kits (LMB primary + Q + R)
| Kit | Role | LMB | Q | R |
|---|---|---|---|---|
| Ember | damage | Bolt 10 dmg, heat bar | Flame Wall 6 m, 5 s, 12 s cd, burns 5/s | Flare 35 dmg 3 m blast, 18 s cd, melts locks |
| Stone | anchor | Rock 20 dmg, 1/s, staggers | Bulwark 4 m cover wall 150 hp, 8 s cd | Slam 5 m knock-up, 14 s cd |
| Tide | control | Jet 5 dmg, Soaked 4 s | Slick 5 m puddle 8 s, guards fall 1.5 s | Lifeline 15 m revive; shorts electronics |
| Gale | mover | Puff 4 dmg, push 2 m | Gust 8 m cone | Updraft lift 6 m + glide |
Combos: Steam (Soaked + fire, blinds 5 s), Freeze (Soaked + Gust, 3 s; rock shatters = KO), Firestorm (Gust through Flame Wall), Battering Ram (Gust/Slam on Bulwark), Meteor (Updraft + Slam).

## Guards and enemies
Knocked out, never killed. Night Guard 40 hp (fodder). Later: Shield Warden (Gust/Slick), Alarm Drone (Tide), Taser Marksman (Stone cover + Updraft), Vault Sentinel mini-boss.

## Stealth blend
Slick, Steam, Freeze work quietly. Shots are loud (nearby guards investigate). Signature: lifting the prize trips the alarm, then a 90 s escorted getaway.

## Text rules
One message at a time, queued, min 2.5 s + 60 ms per char; one objective line, rest in a Tab log; toasts under 8 words; humour from physics, not quips; narrator at most one line per 90 s.
