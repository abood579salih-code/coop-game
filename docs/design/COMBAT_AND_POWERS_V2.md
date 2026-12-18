# CAPERS combat, elements and cover (V2)

Owner: thread "Add elemental powers, combat and cover". Status: first playable (Ember + Tide, cover, shooting) in Level 1.

## Purpose and loop
Four-person crew robs the museum. Every player is an element. Loop per room: **scout, choose quiet or loud, pull the job, escape.**
- Quiet (default): crouch behind cover, lean/peek, slip past. Stealth detection unchanged.
- Loud: shoot or burn guards. Fights are fine but a fight raises guard alertness (fight noise alerts nearby guards), so loud has a clock.
- Heist stays the spine; combat is an option, never removal of stealth.

## Controls (new)
| Action | Default |
|---|---|
| fire (basic shot) | LMB |
| aim (zoom, over-shoulder tighten) | RMB |
| element_1 / element_2 | Q / R |
| lean_left / lean_right | Z / X |
| canister power 1 / 2 (was LMB/RMB) | 1 / 2 |
| drop_power (was Q) | G |

## Shooting model
Everyone carries a **Zap Gauntlet**: hitscan, 8 damage, 0.28 s between shots, 14 m, 40 pellets of heat before a short overheat (2 s lockout; no ammo hunting). Server-authoritative: owner sends `request_fire(origin, dir)`, host re-raycasts from the player's own position, applies damage, broadcasts a tracer effect. Aim (RMB) tightens spread and camera.

## Guards
Guards get `hp` (30 normal, GuardData override), host-only. Damage plus knockdown: at 0 hp a guard is **knocked out** (STUNNED, long, blind) and cannot catch anyone. A hit makes a guard investigate the shooter (alerted). Guard knockout is synced via existing 10 Hz snapshot (STUNNED state) plus a reliable hit/KO effect RPC.

## Cover, lean, peek
- `Cover` group (StaticBody3D with `cover = true` metadata or group "cover"): tables, desks, plinths, walls to waist height.
- While crouching next to cover (within 1 m) the player is "in cover": detection vis_mult 0.5 and a hit-chance penalty for guard shots.
- Lean (Z/X): camera and upper-body offset sideways 0.6 m and a small roll while held; if aiming, peek out to fire. Leaning is replicated as a float on MoveSync so teammates see it. Leaning out of cover removes the cover bonus.

## Elemental kits (permanent per crew slot, 2 skills each)
| Element | Role | Skill 1 (Q) | Skill 2 (R) |
|---|---|---|---|
| Ember (fire) | damage | Fire bolt: projectile, 20 dmg, burns 3 s (5 dps); cd 4 s | Flame wall: line of fire 6 s, burns guards crossing, blocks sight; cd 14 s |
| Tide (water) | support | Splash: soaks targets in a small area, slows 30%, 0 dmg; cd 5 s | Mend: heals 40 hp over 3 s to self/ally in aim, also revives from range; cd 12 s |
| Stone (earth) | tank | Raise cover wall in front of you (instant cover for the team) | Ground slam: stagger guards nearby |
| Gale (air) | control | Gust pushes guards/props | Glide dash |
(Stone and Gale: designed, not in first playable.)

## Combos (status tags on a guard)
- **Soaked + Burn = Steam cloud**: 5 s cloud, blinds guards inside, hides the team (first playable).
- Soaked + Gale = frozen gust (guards stuck 4 s). Stone + Gale = rock volley. Stone + Ember = lava pool. (later)

## Enemy types
1. Patrol guard: 30 hp, normal.
2. Shield guard (later): front blocks shots, Tide/Gale or flank.
3. Heavy (later): 90 hp, resists direct fire, weak to Soaked.
4. Camera/turret: disabled by water (short circuit).

## Not now
New HUD health bars beyond a minimal crosshair + heat bar (HUD owner restyles). Animations for aim/lean/cast: GPT task `gpt-tasks/tasks/` added; we use pose offsets until they land.
