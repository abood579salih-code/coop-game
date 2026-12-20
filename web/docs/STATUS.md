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
| Combos redone (no spam triggers) + on-hit Burn/Soak/Jolt | Gameplay (live) |
| Cloud save by name (Firestore) + backup file | Gameplay (built; needs Firebase apiKey + projectId from the player) |
| Startup split for smooth loading | Gameplay (live) |
| Skill pass: hitboxes, headshots/crits, anti-spam, movement depth (mantle, momentum), Air hover | Gameplay |
| Pacing benchmark + second-element options (proposal first) | Gameplay |
| Enemies, levels, side maps, climbing markup (PLATFORMS, ledgeAt) | Enemies & levels thread |
| HUD, menus, lobby, cards, talent screen, rename to BOMBA | Interface thread |

## Planned next
- Second element unlocked mid-run (self-contained cross-element combos, Spellbreak-like; teammate interactions are automatic bonuses only).
- PvP deathmatch / best-of-3 mode.
- Run pacing: fewer, more meaningful picks; longer levels.

## Open decisions (waiting on the player)
- How the second element works (options coming with the pacing proposal).
- Pacing target numbers.

## Rules for outside AI (ChatGPT)
- Write design docs, research, balance tables and asset specs only. Never edit game code (`src/`, `public/`, configs).
- Read this file and earlier verdicts in `gpt-tasks/` before planning.
- Put each proposal in `gpt-tasks/inbox/NN-short-title.md` (next free number). Claude answers in `gpt-tasks/inbox/NN-short-title.verdict.md` (accepted / changed / rejected, with reasons).
- Compare alternatives and recommend one with concrete numbers. Respect the ownership table; don't duplicate in-progress work.
- Original, non-religious worldbuilding. Inspiration from other games only, never copies.
