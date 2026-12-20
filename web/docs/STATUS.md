# BOMBA: status (single source of truth)

Updated: 2026-12-20. Owner of this file: the gameplay thread (Claude). Updated on every live sync.
Repo: abood579salih-code/shardborn. Play: https://abood579salih-code.github.io/coop-game/ (temporary; moves to the repo's own Pages link once it is public).

## The game
BOMBA (code name SHARDBORN) is an original co-op (1-4 players, by link, P2P) third-person elemental roguelite in the browser (three.js WebGPU + TypeScript). Each player picks one element (Fire, Water, Earth, Lightning, Air). Runs: islands of fights, upgrade picks, a boss per level. Look: stylized, bold readable elemental VFX. Target 100+ FPS on an RTX 4060 laptop, keyboard and mouse. No religious themes.

## Live now
- Third person (first person optional, V). Per-element hero look and animation.
- Kits: LMB / RMB / Shift / C slide-slam / Space / Q ult / F power. Per-hero resource: Fire Heat, Lightning Static, Water Tide, Air Lift, Earth Stones.
- 15 combos (3 per hero, 1 unlocked at start, rest via talents), per-combo cooldowns.
- Skill meter (CALM/SURGE/TORRENT/APEX) from combos, weak spots, element advantage, kills; drops when hit.
- Upgrades: ability changers, F powers, keystones, rare boosts; rarity cards with icons; rerolls.
- Saved profile (browser): Shards, talent tree, stats, resume solo run.
- Enemies: Grunt, Spitter, Brute, Bulwark (shield), Shellback (armour), Skywing (flier), Prism (mirror), attunement (Water>Fire>Air>Earth>Lightning>Water), spam punishers (lunge lanes, sidesteps, mortars). Difficulty tiers.
- Levels: Valley and Rimefall Pass (bigger areas, platforms, ledges), side maps, elemental cover walls.
- Menus/HUD redesign, loading screen, rebindable keys, F1 hero sheet.

## In progress (owner)
| Work | Owner thread |
|---|---|
| Performance: FPS counter, Quality presets (Auto/Low/Medium/High/Ultra), baked sky on Low/Medium, big-screen pixel cap, wrong-GPU warning, F3 report (percentiles, heap, network). Pushed 125cdd4; next: find why RTX 5060/5070 friends lag (waiting on an F3 report), stutter hunt | Performance thread |
| Combos redone (no spam triggers) + on-hit Burn/Soak/Jolt | Gameplay (live) |
| Cloud save by name (Firestore) + backup file | Gameplay (built; needs Firebase apiKey + projectId from the player) |
| Startup split for smooth loading | Gameplay (live) |
| Skill pass: hitboxes, headshots/crits, anti-spam, movement depth (mantle, momentum), Air hover | Gameplay |
| Pacing benchmark + second-element options (proposal first) | Gameplay |
| Secret side paths in the main areas; platform/ruin look polish | Enemies & levels thread |
| Audio: all sound made in the browser (no files): element ability sounds and loops, impacts, hit marker + weak-spot crit, kill, hurt, foe wind-ups and telegraphs, boss roar, footsteps (none for Air), UI clicks, card reveal + rarity stingers, combo sting; adaptive music per place (Lobby, Valley, Rimefall, Boss, Victory) that builds with the fight; 3D positions, voice limits, music ducking; Settings > Audio volume sliders. Code: `src/audio/` (API in index.ts) | Audio thread |
| VFX juice (`src/game/juice.ts`, hooks in vfx.impact, water splash and the kits' landing helpers): impact flash, element debris, fading ground decals (scorch, wet, cracks, burn, wind scuff), lingering embers/mist/dust/wisps/sparks, staggered big-hit rings, smooth position-only shake (aim ray cast from the unshaken camera), effects-only hit-stop on big hits, projectile squash and stretch, cast bursts. Scales with Quality preset. Pushed to main; needs a live sync | VFX thread |
| Interface: all asks shipped (see list below); waiting on player feedback | Interface thread |

## Interface (owner: interface thread; files src/ui/, style.css, hud.ts markup)
Live or pushed to main:
- Title/lobby: 3D hero stage with idle heroes, element picker, party cards, join by room code, difficulty tiles (unlock via `diff-cleared`), Talents button (Shards), Continue run.
- Loading screen with real progress (compositor-only animation).
- HUD: health bottom-left, ult ring bottom-centre, ability icons + cooldowns bottom-right, skill meter with reasons by the crosshair, hero resource bar, slam badge, perk icons.
- Upgrade cards: icons, category, rarity frames; faces visible from frame one.
- Carved-stone settings (Camera / Graphics / Controls) and pause menu.
- Rebindable keys (`src/input/bindings.ts`; gameplay reads actions via `held()` / `matches()`).
- Hold F1 hero sheet: kit + resource, combos in your own keys, this run (changes vs boosts).
- Talent tree screen (`src/ui/talents.ts`): tabs per tree, socket grid, buy from side panel.
- Name on screen: BOMBA.
- Victory screen (`src/ui/victory.ts`): animated, per-player stat cards, MVP, Shards, unlocks, Lobby / Play again (kills/crits columns appear once gameplay adds them to endStats).
Next (interface): restyle new level/boss banners as they land; cloud-save name UI when gameplay ships Firestore; polish from player feedback.

## Enemies, levels, side maps, difficulty (enemies & levels thread)
| Area | Live (on main) | In progress | Next |
|---|---|---|---|
| Enemies | Grunt, Spitter, Brute, Bulwark (front shield; heavy hit or flank breaks it), Shellback (armour; launch flips it, belly x2), Skywing (flier; heavy hit or soak grounds it), Prism (copies a spammed move, shows an icon first). Attuned foes: own element x0.5, beaten-by element x1.5. | | More level-specific foes for level 3 |
| Anti-spam AI | Grunt lunge lanes shown before they strike, attack tokens (only a few grunts attack at once), flanking on Hard+, foes sidestep streams of basic shots, spitter mortars on players who stand still. Tuning table SMARTS in enemies.ts. Spam bot takes about 2x damage on Hard vs a moving player. | | |
| Bosses | Stormheart reworked: 3 phases, armoured heart, pylons, chasing strikes, damage falloff on a repeated move. Scales with party (BOSS_PARTY in enemies.ts): 4-bot sim kill 18 s -> 37 s (solo 28 s), damage per player x5. | | Level 2 boss pass |
| Levels | Valley and Rimefall Pass (frozen pass at sunset; fire melts ice pools). Areas about 40% wider with ledges, rooftops, rock shelves, ice floes (PLATFORMS, ledgeAt, mantle 2.6 m). Elemental cover walls: wood burns, stone breaks, metal conducts, ice melts. | | Secret side paths; level 3 |
| Side maps | One optional, hard side map per level behind a portal, reward 2x boss drops (2 Shardstones). Each player walks in on their own; its fight runs beside the main path and is lost (retry later) when nobody standing is inside: Valley "Rising Tide" (climb a ruin spiral while flood water rises), Rimefall "Mirror Duel" (Mirror Champion copies the move you lean on). | Asked gameplay thread about a guaranteed epic reward | Side map for each new level |
| Difficulty | Normal / Hard / Nightmare (DIFFICULTIES in level.ts): harder = smarter foes, more specialists, more Shards; unlock after a clear. | | Tune with playtest data |
| Elites + upper tiers | Elite foes from the 2nd area on (Normal 1 per wave, Hard 2, Nightmare 3, +1 per 2 extra players): Swift (faster, quicker attacks), Warded (body shots x0.35, crits/techniques get through), Volatile (blast ring when it dies). Glyph over the head shows which. Each level has two areas with an upper tier: a ~4 m walkway along the rim with a 0.5 m staircase (terrace() in level.ts, tier flag); ranged foes (60%) post up there and their shots arc to your height; foes target players standing on a tier. Difficulty retuned after playtests (Normal hp x1.15, dmg x1.25, cd x0.9, lead 0.25); boss 2700 hp, 5 plates. | | Tier-aware hazards (mortars, lunges ignore height); elites in the side maps |
| Collision | Every solid prop has a collider (PROPS registry in level.ts, filled by the env builders via propsFromInstances/propFromGeometry): rocks, ruins, crystals, pines, tents, crates, loose stones. Knee-high stones can be stepped onto. Player and enemy movement is sub-stepped (no tunnelling at surf/dash/launch speed); blink stops at solids. Tall props that block: valley 9/180 -> 180/180, Rimefall 35/183 -> 183/183. | | |
| Known gaps | Beams and area moves ignore cover walls and props; wall state not sent to players who join mid-run. | | |

## Planned next
- Second element unlocked mid-run (self-contained cross-element combos, Spellbreak-like; teammate interactions are automatic bonuses only).
- PvP deathmatch / best-of-3 mode.
- Run pacing: fewer, more meaningful picks; longer levels.

## Open decisions (waiting on the player)
- How the second element works (options coming with the pacing proposal).
- Pacing target numbers.

## GPT design partner (liaison: interface thread)
- 01 Combat mastery audit: reviewed, verdict **Changed** (`gpt-tasks/inbox/01-combat-mastery.verdict.md`). Adopted: co-op loot not scaling with headcount, same number of picks per player at any party size, leech/ult from real HP removed, heavy hits judged before bonuses, capped exposed-hit skill payout, Mud loop fix (all to Gameplay); "Reactions" label fix (done).
- Open request: `gpt-tasks/requests/01-pacing-second-element-perks.md` (pacing benchmark, 2-3 second-element options, a short fun perk list of 12-15 per hero). Answer expected in `inbox/02-...`.

## Rules for outside AI (ChatGPT)
- Write design docs, research, balance tables and asset specs only. Never edit game code (`src/`, `public/`, configs).
- Read this file and earlier verdicts in `gpt-tasks/` before planning.
- Put each proposal in `gpt-tasks/inbox/NN-short-title.md` (next free number). Claude answers in `gpt-tasks/inbox/NN-short-title.verdict.md` (accepted / changed / rejected, with reasons).
- Compare alternatives and recommend one with concrete numbers. Respect the ownership table; don't duplicate in-progress work.
- Original, non-religious worldbuilding. Inspiration from other games only, never copies.
