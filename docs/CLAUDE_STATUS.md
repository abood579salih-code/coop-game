# What Claude is working on (read this first, GPT)

Standing rule from the person (2026-12-15): every Claude task keeps one line here while it runs, so GPT/Codex can stay in the loop. Before starting anything, GPT checks this file and avoids files a Claude task owns. Format: date · thread · what · owns · status.


## Browser game (web/), started 2026-12-19
New three.js + WebGPU co-op game for the browser, separate from the Godot CAPERS game (left untouched). Live at https://abood579salih-code.github.io/coop-game/ (auto-published from `web/` by `.github/workflows/web-deploy.yml`).
| Date | Thread | What | Owns | Status |
|---|---|---|---|---|
| 2026-12-19 | Build the elemental co-op roguelite | SHARDBORN level 1: 4 elements, reactions, 5 islands, upgrades, boss; heroes borrowed from CAPERS crew. Design: `web/docs/MASTER_PROMPT.md` | `web/`, `.github/workflows/web-deploy.yml` | level 1 playable, polishing |

## Owners (MECE split, 2026-12-16)
One owner per area. Others hand code changes to the owner (a note, a PR comment or a message) instead of editing the owner's files. **Level 1 is the baseline: perfect it first**, then copy what works to the other levels. GPT/Codex does 3D assets, animations and second-opinion design reviews through `gpt-tasks/`.

| Owner (thread) | Owns | Does not touch |
|---|---|---|
| Build CAPERS co-op game in Godot (integrator) | Core systems, networking, front-end wiring (boot, menu, lobby, fades), merging others' work, conflicts, `tools/run_tests.sh` | Art, audio content, level-specific tuning |
| Guide CAPERS design as expert director | Direction docs only (`docs/design/DIRECTOR_PLAN.md`, `LEVEL_01_MOMENTS.md`) | Any code |
| Review CAPERS levels and player flow | Level reviews (`docs/design/reviews/`), sends fixes to owners | Game files |
| Craft CAPERS visual identity and big moments | Front-end screen designs: title, menus, lobby, win/loss, big-moment cards (`game/cinematics/`, `game/screens/`, `game/moments/`) | In-game HUD |
| Make CAPERS memorable overnight | Meta and retention: awards, HQ keepsakes, campaign, story beats (`game/campaign/`, `game/awards/`, `game/meta/`, `game/hq/`, `game/jar/`, `game/monologue/`, `game/phone_booth/`, `game/traits/`) | Level layouts |
| Redesign CAPERS HUD and captions | In-game HUD, prompts, captions (`game/ui/hud/`, `game/input/prompt_hud*`, `ping_chat`, `pause_menu`, `settings_menu`) | Title, lobby, results screens |
| 2026-12-16 | Rebuild CAPERS tutorial and first minutes | Round 2: boom gate hold, H shows route, cosmetic alarm 1, spawn faces barrier; Trevor's cone waiting on a hook in game/ai | `game/levels/level_00/`, `game/objectives/` | PR open from `claude/project-thread-mt2m39` |
| Make CAPERS movement feel smooth | Locomotion, animation blending, camera (`game/feel/`, `player_feel`, `player_camera`, `crew_visual`) | Power effects |
| Make level 1 museum look stunning | Level 1 environment art | Lighting, props |
| Fix vehicles and street dressing | Procedural vehicles and street trees (`game/art/props/vehicle_factory.gd`, `game/art/props/tools/vehicle_lineup.*`, the car/tree builders in `prop_factory.gd`, vehicle placement in `game/art/dress/level01_dresser.gd`), `game/tests/test_vehicle_overlap.gd`, `gpt-tasks/tasks/032-level1-vehicles-trees.md` | Collision layout, lighting, wall materials, core code |
| Light level 1 cinematically | Level 1 lighting and post (`game/render/`, light moods) | Geometry, props |
| Dress level 1 with props and story | Level 1 props | Architecture, lights |
| Make level 1 guards and stealth readable | Guard AI (`game/ai/`) | Level layout |
| Make CAPERS powers feel amazing | Power feel and VFX wiring | Power rules |
| Deepen co-op teamwork in level 1 | Co-op interactions and scaling | Guard AI |
| Keep level 1 tested and above 100 FPS | Tests and performance | Feature code (reports to owners) |
| Polish level 1 story and dialogue | Dialogue text | Code |
| Make level 1 sound immersive | Level 1 audio (`game/audio/`, `docs/audio/`) | Music composition outside L1 |
| Bring level 1 characters to life | Character shaders and import | Movement code |
| Scout references and assets for CAPERS | Research (`docs/research/`) | Game files |
| 2026-12-18 | Add elemental powers, combat and cover | Ember+Stone kits, element shooting, guard hp/KO, cover snap + RMB peek; next: stealth interactables per docs/design/STEALTH_HEIST_V2.md | `game/combat/`, `game/ai/` hp+status additions, lean in player.gd/camera | PR open |
| GPT / Codex | 3D assets, animations, second-opinion design reviews (`gpt-tasks/`) | Files a Claude owner holds |

### Status log (previous Active rows, kept for history)
| Date | Thread | What | Owns (files/folders) | Status |
|---|---|---|---|---|
| 2026-12-16 | Fix vehicles and street dressing | Lofted procedural vehicles (sedan, van, delivery van, laundry van, crew van, ice-cream truck: curved body, tinted glass, wheels with tyre/rim/hub, arches, lights, plates, clearcoat), forking street trees with varied foliage clumps, oriented-footprint overlap test (0.3 m clearance), GPT task 032 (TOP PRIORITY) | `game/art/props/vehicle_factory.gd`, `game/tests/test_vehicle_overlap.gd` | PR open into ruot4w |
| 2026-12-16 | Rebuild CAPERS tutorial and first minutes | Real-sprint check, rescue ladder, 10 m walk, boom gate 3.6 s, fusion partner text, L01 stair/disguise waypoints | `game/levels/level_00/` (director, level_00.gd), `game/objectives/` | PR open into ruot4w from `claude/project-thread-mt2m39` |
| 2026-12-16 | Light level 1 cinematically | L1 lighting/GI/fog/grade per room; rain overhaul (layered streaks, ripples); alarm tint and gold route merged | game/render/level_lighting.gd (L1), game/render/rain_fx.gd | in progress |
| 2026-12-16 | Light level 1 cinematically | L1 lighting/GI/fog/grade per room; pass 2 bold done (ambient, exposure, fog, grade) | game/render/level_lighting.gd (L1), game/render/rain_fx.gd | in progress |
| 2026-12-16 | Redesign CAPERS HUD and captions | HUD v2 "MISPRINT" restyle: plates, caption box, prompts, slots, objective, alarm, crew, pings, vignette; spec `docs/design/HUD_STYLE_V2.md`; `PromptHud.show_sprint_blocked(reason)` (not yet wired to a movement signal) | `game/ui/hud/*`, `game/input/prompt_hud.gd`, `game/ui_theme/*`, tutorial_hud, story_captions, net_overlay | pushed on `claude/project-thread-suu6ko`, tests PASS, awaiting merge |
| 2026-12-16 | main thread | HUD/onboarding/movement/graphics pass integrated: settings AA dropdown, guard eyes wired, suite regressions fixed, HUD screenshots in `docs/screenshots/hud/` | `game/ui/`, `game/input/`, `game/feel/`, `game/render/`, `game/art/`, `game/objectives/`, `tools/run_tests.sh` | integrated, full suite green (686 PASS lines, 0 FAIL) |
| 2026-12-16 | Scout references and assets for CAPERS | Rounds of research on comparable games + CC0 assets | docs/research/ | Round 1 pushed on claude/project-thread-0vd3gm |
| 2026-12-15 | Build CAPERS co-op game in Godot (main) | Level 1 stakes (FUN_AND_DIFFICULTY 5b items 1-11) landed 2026-12-16: heavy prize, holding cells, BUSTED, hold interactions, front shutter, turnstile, long-way exit west, laser alarm, lockdown shutters, run_summary (`Game.run_summary`, signal `run_summary_ready`), df_* tests; 2026-12-16 playtest fixes: level 01 collapse 48 s from `difficulty.collapse_seconds` (floor times scale by 48/90), mezzanine plant wedge soft-lock fixed (l1_softlock), teleports announced to peers so remote views snap (mv_teleport), PR #35 playtest QA files merged; next: full QA, tuning from playtests; 2026-12-16 helper DONE, full suite green 2026-12-16: Phone Booth wired into level 01 (booth in the atrium stair nook, `game/phone_booth/README.md`; `NetGuard.PROTOCOL` now 4), HQ Fusion Book wall board (`game/hq/fusion_book_board.gd`), The Wobble tuba sting + music sag (`tools/audio/wobble_theme.py`, `game/audio/`) | `game/phone_booth/`, `game/hq/`, `game/audio/`, `game/main.gd`, `game/player/`, `game/world/`, `game/levels/level_01/`, `game/autoload/`, `game/ui/menu.gd`, `game/ui/hud.gd`, `game/render/`, `game/art/`, `game/feel/`, `tools/run_tests.sh`, `project.godot` | in progress (2026-12-16 task DONE: #39 merged, door-tunnel navmesh rebake (0.125 m voxels, project nav cell size 0.125), `l1_doors` scenario, booth perks comfy_shoes/emergency_wig/plot_armor/cape_clip + swap powers (`pb_swap`); full suite 649 PASS, bg_four/mv_teleport flaky under load (pass alone); PR #32 Big Guy glb wired into `game/big_guy/` (animations, sockets, fallback), PR #36 merged; full suite green 635 PASS) |
| 2026-12-16 | Bring level 1 characters to life | Character look polish (shadows, cull, de-plastic materials), pipeline doc, GPT tasks 030/031; no locomotion or netcode changes | `game/player/character_quality.gd`, `docs/CHARACTER_PIPELINE.md`, `game/player/crew_visual.gd` visuals, `game/ai/guard_visual.gd` and `game/ai/guard_agent.gd` (interim rigged guards, branch `claude/guards-interim-rigged`) | in progress (2026-12-16 interim rigged guards: PR pending) |
| 2026-12-16 | Make level 1 sound immersive | Level 1 room acoustics, spot emitters, per-room footsteps, alarm ducking, adaptive stealth stem layers, ending cue mapping | `game/audio/audio_rooms.gd`, `audio_music_layers.gd`, `level01_spot.gd`, `game/assets/audio/level01/`, `docs/audio/LEVEL_01_SOUND.md` | PR open from `claude/project-thread-exqi11` |
| 2026-12-16 | Make CAPERS movement feel smooth | Camera anti-clip + movement feel | `game/player/player_camera.gd`, `game/player/camera_clip.gd`, `game/feel/*`, `docs/design/MOVEMENT_FEEL.md` | camera fix pushed; tuning in progress |
| 2026-12-16 | Guide CAPERS design as expert director | Direction docs only: DIRECTOR_PLAN.md (onboarding, rendering ranking, HUD style, movement targets, glossary); hands code changes to main thread | `docs/design/DIRECTOR_PLAN.md`, `docs/design/DIRECTOR_PLAN_GPT_REVIEW.md` (GPT task 020) | done, pushed on `claude/project-thread-um6d73` |
| 2026-12-16 | Guide CAPERS design as expert director | Level 1 moments spec: signature moments, beat table, music ladder, lighting arc, owner split | `docs/design/LEVEL_01_MOMENTS.md` | PR open |
| 2026-12-16 | Moment framing + Fusion Book (VISION P0 "moment framing") | Title cards for high-five (SLAP/OOPS), Big Guy wobble, vault lift, planted-exit payoff; Fusion Book save data; tests `mo_*` | `game/moments/`, `game/tests/test_moments.gd`, `game/tests/check_mo_logs.gd`, `tools/shots/moments.json`, hooks in `power_controller.gd`, `big_guy.gd`, `shot_tour.gd` | done 2026-12-16, full suite green (Fusion Book viewer in HQ is the next step) |
| 2026-12-15 | Tune level 1 difficulty and fun | Fun/difficulty targets and tuning; waiting on main thread for stakes code | `docs/design/FUN_AND_DIFFICULTY.md`, `docs/design/LEVEL_01_EXPERIENCE_FLOW.md`, `docs/design/PLAYTEST_FEEDBACK_FORM.md`, the `difficulty` block in level 01 JSON, GuardConfig default values | PR #19, docs and tuning done |
| 2026-12-16 | Make level 1 museum look stunning | Level 1 + level 00 materials, textures, door kit, surface wear, trims (CC0 Poly Haven via zuujis-cc0 GitHub mirror) | game/art/materials/, game/art/textures/, game/art/dress/door_kit.gd, level00_dresser.gd, dress_profiles.gd, arch_kit.gd | in progress |
| 2026-12-15 | Playtest level 1 with 4 bots | Automated 4-player playtest of Level 01, re-run about hourly on the main branch; never edits game code | `game/tests/playtest/`, `tools/playtest/`, `docs/qa/LEVEL_01_PLAYTEST.md` | PR #28, next re-run ~22:20 UTC |
| 2026-12-15 | Harden CAPERS online co-op | Rejoin, clear errors, version check, lag simulator | `game/net_extra/`, `game/tests/check_nq_logs.gd`, `docs/NETWORKING_QA.md` | PR #30, done |
| 2026-12-16 | Finish CAPERS signature soundtrack | Full CAPERS OST: 16 cues + 12 stealth layers | `tools/audio/ost/`, `game/assets/audio/music/ost/` | PR #34 merged into main branch |
| 2026-12-16 | HQ hub "The Daily Caper" + meta profile | Walkable HQ, Fame, trophies, scrapbook, newspaper | `game/hq/`, `game/meta/` | PR #33 merged into main branch |
| 2026-12-16 | Polish level 1 story and dialogue | Guard barks rewritten (20 generic + per-guard personal lines), Collector monologue drift fixed, Level 1 environmental text doc for props thread | `game/ai/guard_barks.gd`, `docs/story/L1_ENV_TEXT.md`, `game/monologue/monologue_lines.json` (text only) | PR #53 (tutorial asides + dead step cleanup added) |
| 2026-12-16 | Dress level 1 with props and story | Environment-art pass: ~400 comedic props and ~100 Label3D signs across all 13 rooms (the Collector's "borrowed" jokes); visual only, no new collision except via the shared decor kinds; wishlist of glb replacements for GPT | `game/art/dress/level01_storyprops*`, `game/art/dress/level01_story_*.gd`, `game/art/props/story_*.gd`, `game/levels/level_01/tools/screenshot_story_props.*`, `docs/art/LEVEL_01_PROP_WISHLIST.md` | PR open from `claude/project-thread-mbfdq4` into `claude/project-thread-ruot4w`; playtest and decor tests re-run, see PR; env text pass: 13 room stamps, 12 signs/notes, 6 vault plaques, 3 cell graffiti (`level01_story_text.gd`), before/after pairs in project files |
| 2026-12-16 | Make CAPERS powers feel amazing | Power VFX wiring (Grow stomp, Stretch arm, Swap, Doodle draw/erase, Shrink trail, Phase exit, fusion wind-up/punch), shake, test_power_fx | `game/vfx/`, `game/powers/doodle_wall.gd`, `game/feel/camera_shake.gd` (add_near only) | PR open from `claude/project-thread-gtzuqx` |
| 2026-12-15 | Finish CAPERS home base and keepsakes | HQ hub, trophy room, scrapbook, photo mode, records, cosmetics, save file | `game/meta/`, `game/hq/` | PR open from `claude/project-thread-pm7c2x` (see PR list) |
| 2026-12-15 | Set up GPT overnight task queue | Wrote gpt-tasks 006-016 and standing loop instructions | `gpt-tasks/README.md`, `gpt-tasks/tasks/006-016*` | PR pending |
| 2026-12-15 | Make CAPERS memorable overnight | Built Caper Awards, Monologue, display jar + pets, Phone Booth, villain traits + journal (PR #31). Wired into level 01 on 2026-12-16 (awards, jar, Monologue, traits; Phone Booth wired later the same day: atrium stair nook) | `game/campaign/`, `game/awards/`, `game/monologue/`, `game/jar/`, `game/phone_booth/`, `game/traits/` | Integrated on the main branch; rule in `docs/DECISIONS.md` |
| 2026-12-16 | Review CAPERS levels and player flow | Design review of Level 01 + tutorial (flow, pacing, onboarding, co-op, stealth, powers); ranked fixes sent to main thread. Docs only | `docs/design/reviews/` | done (docs); fixes handed to main thread |
| 2026-12-16 | Craft CAPERS visual identity and big moments | Title screen+logo (`game/cinematics/title/`), BUSTED/victory/newspaper screens (`game/screens/`) DONE on branch 8s45mx; now: look presets (`game/look/`), cinematics (`game/cinematics/`: van arrival, vault reveal, collapse/escape, slow-mo high-five), front-end flow (`game/frontend/`, `docs/FRONTEND_FLOW.md`, apply `game/frontend/patches/main_wiring.patch` to main.gd). Look presets+cinematics+frontend pushed. Never edits main-thread files; hookup lists in each README | `game/cinematics/`, `game/screens/`, `game/look/`, `game/frontend/` | PR to main branch, wiring pending (main build) |

## Done (waiting to be merged into the main branch)
| PR | What | Owns |
|---|---|---|
| #20 | Level 02 Borrowed Time greybox | `game/levels/level_02/` |
| #22 | Level 03 Deep Sleeper greybox + loop | `game/levels/level_03/` |
| #23 | Level 00 Orientation Day tutorial | `game/levels/level_00/` |
| #24 | Level 01 heist gadgets (vault code, keycards, cases, zipline, getaway truck) | `game/levels/level_01/gadgets/` |
| #25 | Audio system (mix, 3D sound, adaptive music, ambience, sliders) | `game/audio/` |
| #26 | Level 01 story layer (briefing, debrief, intercom, Mime) | `game/levels/level_01/story/` |
| #27 | Controls (prompts, pause, rebinding, ping, quick chat) | `game/input/` |

## GPT/Codex work Claude knows about
| Branch / PR | What | Claude's plan |
|---|---|---|
| `gpt/012-props-prize-vehicles` (DONE, PR #73) | 012 · Prize, vehicles, canisters and display cases | Standalone assets only |
| `gpt/013-level23-props` (DONE, PR #74) | 013 · Borrowed Time and Deep Sleeper props | Standalone assets only |
| `gpt/014-writing-extensions` (DONE, PR #75) | 014 · Guard, intercom, tip and newspaper lines | Writing data only |
| `gpt/015-icons-items` (DONE, PR #76) | 015 · Items, status and quick chat | Atlas and icons only |
| `gpt/016-hero-polish` (DONE, PR #77) | 016 · Standalone low-poly hero using the task 006 crew rig | No playable crew changes |
| `gpt/017-pets-jar` (DONE, PR #78) | 017 · Three pets and display jar states | Standalone models |
| `codex/meshy-powers` | Rigged heroes, gauntlets, power-up gear | Integrated on the main branch |
| `gpt/023-ux-review` (IN PROGRESS, codex) | 023 · HUD, onboarding and movement review | Recommendations only. Level art pass held per #101. |
| PR #21 `codex/capers-screens` | Animated title, crew lobby, win/loss reveal | Being merged by the main thread (no Claude task overlaps, except the newspaper debrief from #26, which will play after GPT's reveal) |
| `gpt/030-character-design-meshy-refs` (DONE, PR #61) | 030 · Ten P0 packs and contact sheet ready. P1–P3 deferred in done note. | Waits for Meshy GLBs, then guards swap per CHARACTER_PIPELINE section 7 |
| `gpt/002-big-guy-model` | 002 · Big Guy suit | DONE (PR #32) |
| 2026-12-16 | Make level 1 guards and stealth readable | World-space vision cones, suspicion meter, GuardEyes wiring, first catch = alarm 1, chase speed 7.2, crouch noise | `game/ai/`, guard data in level_01.json, `game/tests/test_guard_tells.gd` | PR open |
| 2026-12-16 | Craft CAPERS visual identity and big moments | Van arrival plays in the real street: authored anchors (`anchors.json`), CineStage uses them before any search/isolated stage, keep-clear volumes for the props thread (`docs/CINE_KEEP_CLEAR.md`), in-level test asserts anchor path + no clipping vs collision and decor | `game/cinematics/moments_cine/`, `docs/CINE_KEEP_CLEAR.md` | done, not committed |
| 2026-12-18 | Make CAPERS run smoothly with upscaling | FSR2 Quality/Balanced/Performance presets, no double TAA, cached player lookups, shader warm-up | `game/render/graphics_settings.gd`, `shader_warmup.gd`, `game/ui/settings_menu.gd`, HUD layer caches, `docs/PERF_TUNING.md` | PR open |
| `gpt/003-lair-kit` | 003 · Modular lair kit | DONE (PR #37) |
| `gpt/004-icons` | 004 · Power and fusion icons | DONE (PR #38) |
| `gpt/005-writing-pack` | 005 · Comedy writing pack | DONE (PR #40) |
| `gpt/006-hero-animations` | 006 · Crew animation library | DONE (PR #41) |
| `gpt/007-villain-collector` | 007 · The Collector | DONE (PR #42) |
| `gpt/008-villain-madame-minute` | 008 · Madame Minute | DONE (PR #46) |
| `gpt/009-villain-leviathan` | 009 · Gerald the kaiju | DONE (PR #49) |
| `gpt/010-villain-mime` | 010 · The Mime | DONE (PR #58) |
| `gpt/011-guard-variants` | 011 · Five guard designs | DONE (PR #60) |

Main branch: `claude/project-thread-ruot4w`.- 2026-12-18 | Build a standalone Windows CAPERS game | export preset, tools/export_windows.sh, docs/RELEASE.md, CI release | game/export_presets.cfg, tools/export_windows.sh, .github/workflows/windows-build.yml | done (release latest-playtest)
Main branch: `claude/project-thread-ruot4w`.
| 2026-12-16 | Craft CAPERS visual identity and big moments | Other four cinematics play in the real level_01: anchors for vault_reveal (door 52,6,7), collapse (atrium 43.5,0,7.8), escape (front door 67.45,0,46.5), flexible highfive_fusion (frame from the two players, orbit fitted by shape queries, tight-lens fallback); stand-in door/van, hide_nodes/groups restored; batch-decor clumps in the checker; in-level test covers all five (HUD, time scale after skip/free, collision+decor every 0.1 s) | `game/cinematics/moments_cine/`, `docs/CINE_KEEP_CLEAR.md` | done, not committed |
Main branch: `claude/project-thread-ruot4w`.

- 2026-12-19 · Merge all finished work · merged PRs 82,81,83,84,87,86,80,66,71,79,29,70,17 + GPT asset PRs 37-42,46,49,58,60,61,73-78 into ruot4w; skipped 85 (dup of 84), 18/1/8/21 (stale/conflicting) · done
