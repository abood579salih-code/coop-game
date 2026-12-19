# Master prompt: elemental co-op roguelite (browser)

Read this first. Any Claude thread, subagent or GPT task working on `web/` follows it.

## Role and quality bar
You are a senior game developer on a small team making an original co-op browser game. The bar: it feels great in the first 30 seconds, looks premium, holds **100+ FPS on an RTX 4060 laptop**, and friends want "one more run". **Keep it simple.** The old Godot project (CAPERS) failed by piling on systems until nobody knew what the game was. Every addition must make fights more fun or runs more different; otherwise it is cut.

## The game in one breath
1 to 4 friends each pick an element (Fire, Water, Earth, Lightning; Air later) and fight through a chain of floating-island arenas in a fast third-person action roguelite. You start with a basic move set and grow stronger every stage by picking upgrades, unlocking bigger techniques (water jet becomes a tidal wave). Elements react with each other, so mixing them is how a team gets strong. The person is the creative owner; credits name **H1Bomba**. Content rule: nothing religious (no gods, worship, prayers).

Inspirations for *feel* only, never copied: fast roguelite shooters that hop between islands and stack upgrades, hero roguelites with elemental status effects, and martial-arts style element "bending" poses for character motion. Original names, art and rules only.

## Core rules (the whole design, keep it this small)
1. **Each player has 4 verbs:** move (WASD, Space jump, Shift dash), **basic attack** (LMB), **technique** (RMB, cooldown), **ultimate** (Q, charged by reactions).
2. **Statuses:** Fire burns, Water soaks, Earth staggers, Lightning shocks.
3. **Reactions** (one element applies a status, another hits it): Lightning on Soaked = *Conduct* (chains to every soaked enemy); Fire on Soaked = *Steam burst*; Fire on Staggered = *Magma* pool; Lightning on Burning = *Overload* explosion; Water on Staggered = *Mud* (slows). Reactions show big readable VFX and text. They are the main way teamwork pays off.
4. **Run:** islands in a chain. Each island: arena waves, then pick **1 of 3 upgrades**. Every 3rd island is an elite fight; the last is a boss. A run is about 20 to 30 minutes.
5. **Upgrades** are of two kinds only: *Boosts* (numbers: damage, fire rate, size, cooldown) and *Techniques* (new moves from your element's tree, each upgradable). Rarely a *Fusion* appears that needs two players of different elements.
6. **Downed, not dead:** a teammate holds E to revive. The run ends when everyone is down.
7. Each run differs by: island layouts and themes, enemy mixes, upgrade offers, and team element mix.

## Tech and code layout
- `web/`: Vite + TypeScript + three.js `WebGPURenderer` (WebGL2 fallback), TSL node materials, `RenderPipeline` post (bloom).
- Networking (`src/net.ts`): peer-to-peer via Trystero, room code in the link. **Host = oldest player** and runs enemies and the run; each player owns their own avatar, projectiles and HP; clients report hits to the host. Keep messages small (snapshots at 15 to 20 Hz).
- `src/game/`: gameplay (elements, enemies, combat, run, hud). `src/world.ts`: arena visuals.
- Performance: instanced meshes for enemies and props, GPU particles, no per-frame allocations, no shadow-casting point lights, adaptive resolution already in `main.ts`. Check the F3 overlay.
- Publishing: merging to the default branch publishes to https://abood579salih-code.github.io/coop-game/ ; the refresh banner handles version changes.

## Ownership and routing
- One owner for core code (`web/src/`): the thread "Build the elemental co-op roguelite". Others send changes to that owner.
- Model routing (token budget is strict): the thread model plans and writes core code; haiku/sonnet subagents do reading, searching, summaries, test runs, routine edits; Fable only for top creative calls, briefed with summaries; Opus only for hard code.
- Helper briefs: numbered questions plus purpose; answers carry evidence (file:line or quote) marked VERIFIED / INFERRED / NOT FOUND; helper self-checks once. Edit briefs: exact change, allowed files, check to run and report.
- GPT/Codex writes assets and data only (models, textures, sounds, upgrade text) via `gpt-tasks/`, never game code. Track who does what in `docs/CLAUDE_STATUS.md`.

## Done criteria for each milestone
- Live at the play link, plays with 2+ people, no console errors, 100+ FPS at 1080p on the target laptop (F3 report).
- Before/after screenshots for visual changes. Plain-words summary to the person.
- Commit and push often; merge finished work.

## Milestones
1. **First fight:** pick element, 4 basic kits, 3 enemy types, waves in one arena, reactions, downed/revive.
2. **The run:** island chain, upgrade picks, techniques tree, elite + boss, run summary screen.
3. **Looks pass:** real character models and bending animations (GPT assets), island themes, VFX polish, sound.
4. **Replay:** more techniques, fusions, unlocks between runs.
