# Research Round 01 (2026-12-16)
Scout thread. Sources checked by helpers; VERIFIED = page read. Ideas only, no IP copied.
Not repeated here: items already in GRAPHICS_RESEARCH.md. Note: docs/design/LEVEL_01_MOMENTS.md is not on this branch.

| # | Finding | Why it matters | Source / licence | Route to | Effort / impact |
|---|---|---|---|---|---|
| 1 | Stealth detection is staged: unique sound, cone focuses, then fill (green to yellow) before caught. Only ONE view cone shown at a time. Same cone size on every difficulty so players can learn the rules. | Readable guards are the core of Level 1 fun | gamedeveloper.com/design/game-design-deep-dive-dynamic-detection-in-i-shadow-tactics- (VERIFIED) | guards/stealth, HUD | low / high |
| 2 | Guards "bark" tiered lines saying what they noticed ("I saw the light go out over there"). Sound distance counts through doors/chokepoints (10 m through a wall can act like 50 m). Guard vision checks several body points, needs more visible when player crouches. | Tells players why they were spotted; fair stealth | gamedeveloper.com/design/bringing-balance-to-stealth-ai-in-splinter-cell-blacklist (VERIFIED, blog summary of GDC 2014) | guards/stealth, Level 1 sound | med / high |
| 3 | Input buffer about 0.12 s; coyote time about 5 frames at 60 Hz (about 80 ms); buffers 4 to 8 frames. Do not use big coyote windows to hide lost inputs. | Fixes "stiff movement" cheaply | gamedev.net/news/4298 ; kindatechnical.com/game-development/input-buffering-coyote-time-and-game-feel.html (VERIFIED; ms conversion is inferred) | movement/camera | low / high |
| 4 | Dynamic third-person camera as separate modifiers (area, speed to distance/FOV, target focus, line-of-sight pull-in). Player input always overrides. | Camera that helps without fighting the player | unrealengine.com/tech-blog/six-ingredients-for-a-dynamic-third-person-camera (VERIFIED, no numbers) | movement/camera | med / med |
| 5 | Tutorials: teach in context, just in time; "hard games should not have hard tutorials"; prime, teach, observe. | Player got lost in tutorial | gamedeveloper.com/design/the-art-of-the-tutorial-when-to-hold-a-player-s-hand-when-to-let-it-go ; gdcvault.com/play/1020131 ; gamedeveloper.com/design/how-onboarding-should-be-applied-to-tutorials (VERIFIED, summaries) | onboarding | low / high |
| 6 | Ping system lets squads coordinate without voice (spot, dibs, agree, thanks). Respawn tested with mics muted to prove it. CAPERS has no voice yet, so pings are the voice. | Co-op comms with no mic | pcgamer.com/apex-legends-ping-system-is-a-tiny-miracle-for-fps-teamwork-and-communication ; gamedeveloper.com/design/respawn-played-with-muted-mics-... (VERIFIED) | co-op, HUD | med / high |
| 7 | Polyhaven assets are all CC0; usable: marble_tiles, wood_floor_deck, beige_wall_001, castle_wall_slates, brown_leather, checkered_pavement_tiles, Chandelier_01, Camera_01, ballroom HDRI. See ASSET_CATALOG.md. | Real surfaces and props for the "not blocky" push | polyhaven.com/license (VERIFIED CC0) | Level 1 museum look, lighting, props | low / high |
| 8 | Godot docs: Lightmap GI works on low-end PCs; VoxelGI is "fairly demanding on the GPU", for small/medium scenes. No frame-time numbers found, so measure in-engine. | GI choice affects the 100 FPS target | docs.godotengine.org .../using_voxel_gi.html, using_lightmap_gi.html (VERIFIED meta text only) | lighting, QA/perf | med / high |
| 9 | Fonts (OFL, verified): Bangers (already used), Bowlby One, Lilita One, Bungee, DynaPuff. | Comic HUD type; ties to HUD text-size cleanup | fontsource.org/fonts/<name>/about | HUD | low / med |
| 10 | Credits gap: Anton, Bebas Neue and others planned in GRAPHICS_RESEARCH but not in any CREDITS file. Oculus audio needs credit on screen. | Licence hygiene before release | repo CREDITS.md files (VERIFIED) | main build | low / med |

## Gaps (next round)
- CC0 museum ambience, marble footsteps, alarm SFX (freesound CC0 filter), velvet rope, stanchion, pedestal, display case, brass, glass, carpet, dim night HDRI.
- Godot 4 SSR/GI add-on with licence; SDFGI vs VoxelGI frame costs; Helldivers-style ping talk.
- Real museum-heist reference breakdowns (lighting/level flow).

## GPT tasks suggested
Make low-poly-to-mid museum props missing from CC0 (pedestal, display case, velvet-rope stanchion, security camera, gift-shop shelf) so no licence risk.
