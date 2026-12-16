Status: IN PROGRESS (codex)

# 030: Character design and Meshy-ready reference images (DO THIS NEXT, highest priority)

**Why:** the person says the guards look cheap (they are interim crew GLBs, `docs/CHARACTER_PIPELINE.md` section 7). GPT designs every non-crew character as reference images. The person uploads those images to Meshy (image-to-3D) and hands the GLBs back. **You do NOT model, rig or animate in this task. Design and draw only.**

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/CHARACTER_PIPELINE.md`, `docs/ART_DIRECTION_V2.md` (look: stylized-realistic, modern animated superhero film, realistic PBR materials on clean, slightly chunky forms, 10 to 15% chunkier than life), `docs/crew/README.md` and the crew renders in `docs/screenshots/crew/` and `docs/crew/*.png` (the quality bar: organic silhouettes, layered cloth, readable at 15 m). Characters must look like the same sculptor made them and the crew. Also read `docs/story/STORY.md` (villain bios), `docs/levels/level_01_opening_night.md` (guard table, lines 205-215), `docs/design/LEVEL_01_EXPERIENCE_FLOW.md`.

## Deliverables per character (all PNG, in `game/assets/characters_ref/<id>/`)
1. `front.png`, `side.png`, `back.png`: clean turntable views, 2048 px tall each, same height and scale across the three, feet on the same baseline.
2. `concept.png`: one 3/4 hero concept image (personality pose allowed here only), 2048 px tall.
3. `brief.md` (under 25 lines): final design decisions (silhouette, outfit, palette hex codes, props, height in m, build, age), what you changed from this task's brief and why, the exact image prompt you used, and the list of separate prop images if any.
4. Optional `prop_<name>.png` (single prop on plain background, 1024 px) for props that must stay separate (see rules).

## Meshy-friendly rules (strict, Meshy fails on these)
- Neutral A-pose: arms about 35 degrees from the body, legs shoulder width, hands open with fingers visible and separated, neutral face (mouth closed, eyes open, looking forward), head level.
- Single character per image, full body, feet visible, nothing cropped.
- Plain flat light-grey background (#d9d9d9), even soft lighting, no cast shadows on the background, no baked dramatic lighting, no rim light.
- No text, logos, signage, watermark, speech bubbles or motion blur.
- No cape, coat tail, hair or prop occluding the body in front/side/back (capes and long coats hang straight and tight, or are drawn short; a cape that flows is allowed only in `concept.png`).
- Props held in the hand are NOT drawn in the turntable; list them as optional separate images. Worn gear (vest, belt, badge, hat, radio) is drawn on the body.
- Same character, same outfit, same proportions in all four images (generate front first, then use it as the reference for side, back and concept; check hands, buttons and badge placement match).
- Palette: matches the crew style (physically plausible colours, no neon, no pure black or pure white; guards get one strong accent colour so they read at 15 m).
- Heights: crew about 1.8 m; guards 1.75 to 1.95 m; The Collector and other villains per table.

## Character list
| id | Role | Level | Priority |
|---|---|---|---|
| guard_generic | Generic museum security guard base body + 3 variant palettes (`guard_generic/variant_a`, `variant_b`, `variant_c`, each its own front/side/back/concept) | 1, 2, 3 | P0 |
| dale | Doorman Dale (g1), street door guard | 1 | P0 |
| darlene | Desk Darlene (g2), lobby desk guard | 1 | P0 |
| gary | Gary (g3), gallery and atrium patrol | 1 | P0 |
| shelly | Shelly (g4), atrium patrol, statue admirer | 1 | P0 |
| mezz_morris | Mezz Morris (g5), mezzanine patrol | 1 | P0 |
| monitor_mo | Monitor Mo (g6), security office | 1 | P0 |
| collector | The Collector (Cornelius P. Mint), villain, seen on posters, plush, briefing and statue reference (the 10.5 m statue is task 018/F6) | 1 | P0 |
| brenda | Brenda from Henchman Resources, orientation tape host | 0 | P1 |
| auntie_static | Auntie Static, laundromat owner, briefs every run | HQ, 1 | P1 |
| mime | The Mime, silent partner, in every lair | 1 (hidden), 5, secret | P1 |
| madame_minute | Madame Minute (Wilhelmina Minute) | 2 | P2 |
| leviathan | Leviathan ("Admiral" Barnaby Brine), small man, enormous hat | 3 | P2 |
| clive_mudge | Clive Mudge, defecting henchman, the Package | 3 | P2 |
| madge_hush | Madge Hush, rescued hero in case 14 | 1 | P2 |
| benchley | Benchley, informant on the park bench | 1 (street) | P3 |

Do P0 first, then P1, then P2, then P3. Level 2 named guards (Tick, Tock, Hank, Sue, Frank, Sid, Dave, Pete, `docs/levels/level_02_borrowed_time.md:305-317`) reuse `guard_generic` palettes for now; do not design them here.

## Design briefs (sources in brackets; VERIFIED = in docs, INFERRED = my reading, you may override with reason)
- **guard_generic:** the museum's night security, stylized-realistic, not cartoon. Dark-navy uniform shirt and trousers, utility belt with radio, torch and keys, peaked cap or none, sturdy boots, shoulder badge shape (no text). Three variant palettes by accent: A amber (lobby/street), B teal (ground/atrium), C crimson (upper floors/vault). Level 2 and 3 can recolour. Average build, 1.85 m, 30 to 45. Detailed shapes, no flat-colour toy look. [level_01:207-212 VERIFIED guards exist; look INFERRED]
- **dale:** Doorman, front of house, ceremonial more than tough. Greatcoat with epaulettes and a doorman cap, white gloves (open hands), tall, a little stooped, likes to wave people in; sneezes every 30 s so give him a handkerchief tucked in his breast pocket (worn, not held). 1.9 m, 55 to 60. [level_01:133, 207 VERIFIED; look INFERRED]
- **darlene:** Desk guard, bored but sharp, loves the break-room cake. Short-sleeve security shirt, lanyard with badge (no text), cardigan on shoulders, reading-glasses pushed up, hair in a practical bun. 1.7 m, 40 to 50, solid build. The desk is NOT part of the character. [level_01:134, 208 VERIFIED; look INFERRED]
- **gary:** Gallery and atrium walker on a long patient loop (about 45 s per visit), waits 4 s at the dock door. Heavy-set, slow, comfortable shoes, flask-sized thermos clipped to belt, tired friendly face, grey at the temples. 1.9 m, 45 to 55. [level_01:147, 209 VERIFIED; look INFERRED]
- **shelly:** Admires the Collector statue for 3 s and "never looks up". Slim, upright, quietly fan-girl: a small Collector pin (no text, a simple crown glyph) on the lapel, neat ponytail, sensible heels-free shoes. 1.75 m, 25 to 35. Players can step on her when shrunk, so keep feet normal size. [level_01:155, 210, 226 VERIFIED; look INFERRED]
- **mezz_morris:** Mezzanine patroller on a fixed readable loop. Lean, brisk, gaunt, high-collar jacket, binoculars on a strap round the neck (worn), glints on glasses. 1.85 m, 35 to 45. [level_01:211 VERIFIED; look INFERRED]
- **monitor_mo:** Sits at the monitors for 20 s, "can't resist a snack", eats a doodled donut. Round, cosy, headset with mic around the neck, hoodie under open security jacket, crumbs allowed on the front (modelled, not texture-only noise). 1.7 m, 30 to 40. [level_01:160, 212, 243 VERIFIED; look INFERRED]
- **collector (Cornelius P. Mint):** Curator who talks like a museum audio guide, owns one of everything, never uses the powers (resale value), fears creases. Elegant, upright, vain, immaculate: tailored ivory-and-gold three-piece suit, white gloves, a small brass crown pin and curator's lanyard, a masked brow (the statue is a masked "villain-king" in marble, `docs/ART_DIRECTION_V2.md:46,90`; the live man is a precise, slightly pompous collector). About 1.9 m, 50, slim. Draw him WITHOUT the huge cape for the turntable; a short half-cape at most. [`docs/story/STORY.md:50-53`, ART_DIRECTION_V2:46 VERIFIED; look INFERRED]
- **brenda:** Cheerful pre-recorded HR trainer, voice only in the tape, shown on a monitor and a poster, gold (#f5b800) is her UI colour (`docs/design/DIRECTOR_PLAN.md:290`). Bright smile (closed-mouth for the model), blazer, name tag with no text, headset, 1.7 m, 40 to 45. [level_00:9 VERIFIED; look INFERRED]
- **auntie_static:** Retired sidekick, owns the Soap Opera Laundromat, briefs every run over walkie with squelch. Warm, wry, 70s, sturdy, apron over a faded old sidekick costume (domino-mask shape pushed up in grey hair), reading glasses on a chain, fuzzy slippers, small radio clipped to the apron. 1.6 m. [STORY.md:13, SCRIPT.md:13-19, VISION.md:61 VERIFIED; look INFERRED]
- **mime:** Former coat-check attendant, tired, owed a tip, never speaks. Classic mime read but grounded and sad-kind: striped top, braces, beret (the "one black beret in the lint trap", STORY.md:109), white-gloved open hands, face makeup readable but subtle, tip hat is a separate prop `prop_hat.png`. Stands very still in a lair like a statue. 1.8 m. [STORY.md:19, 75, 109-111, VISION.md:70 VERIFIED; look INFERRED]
- **madame_minute (Wilhelmina Minute):** Most punctual woman alive, born eleven days late, agenda in hand (separate prop). Severe, elegant, Edwardian-tinged evening gown with clock-face brooches and a pocket-watch chain, upright, 1.8 m, 55. [STORY.md:65-68 VERIFIED; look INFERRED]
- **leviathan (Barnaby Brine):** Small self-taught admiral, enormous hat, gets seasick in the bath, whispers near the floor, laminated notices. Short (1.55 m), round, proud, oversized bicorne-style admiral hat that reads from far, brass buttons, slightly green complexion. [STORY.md:70-73, level_03:3-10 VERIFIED; look INFERRED]
- **clive_mudge:** Assistant Tooth Brusher to Gerald, anxious, chatty, big on procedure, high-vis vest, calls everyone "colleague". Thin, nervous, hard hat and harness straps (no text on the vest), 1.75 m, 30. The cut strap is a separate prop. [level_03:267-273 VERIFIED; look INFERRED]
- **madge_hush:** Retired librarian telepath in display case 14, hears everyone's thoughts. Small, elderly, cardigan and cat-eye glasses, finger-to-lips hint allowed in concept only, 1.6 m. [STORY.md:96, SCRIPT.md:10-19 VERIFIED; look INFERRED]
- **benchley:** Man on a park bench who supplies one tip per run and asks you not to say who told you. Overcoat, hat pulled low, newspaper is a separate prop, A-pose standing for the model (seated pose later). 1.8 m. [STORY.md:13 VERIFIED; look INFERRED]

## Process and checks
1. For each character: draw front, check it against the crew look, derive side and back, then concept. Keep a single seed or reference chain so identity holds.
2. Self-check each image against the rules above (one character, A-pose, grey background, no text, hands open, 2048 px tall). Fix before moving on.
3. Write `brief.md`. Add a contact sheet `game/assets/characters_ref/_contact_sheet.png` (all fronts side by side, same scale) so the person can approve silhouettes quickly.
4. Do not edit anything else under `game/`. Output paths: `game/assets/characters_ref/**` only (plus your done note).
5. Report in the done note which characters are finished, so the person can start uploading to Meshy in priority order. The person will hand back GLBs; do not attempt to generate 3D.

## Acceptance checklist
- [ ] P0 characters complete (guard_generic x3 variants, dale, darlene, gary, shelly, mezz_morris, monitor_mo, collector); P1 to P3 as limits allow, listed in the done note.
- [ ] Every character has `front.png`, `side.png`, `back.png`, `concept.png`, `brief.md`.
- [ ] Silhouettes distinguishable at thumbnail size on the contact sheet.
- [ ] Branch `gpt/030-character-design-meshy-refs`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/030.md` written (under 15 lines, with the PR number).

## Follow-up (after the person returns Meshy GLBs)
Only start when GLBs for a character exist in `game/assets/characters_meshy/<id>/` (the person puts them there). Then GPT does rigging and animation per `docs/CHARACTER_PIPELINE.md`:
- Skeleton: the shared humanoid skeleton from section 4 (`Hips` root, `Spine`, `Chest`, `Head`, arms, legs; required bone names `Head`, `Chest`, `RightLowerArm`, `LeftLowerArm`, `RightHand`, `LeftHand`), no bone scale, one `Skeleton3D`, one `AnimationPlayer`. Optional `Hair_*`, `Cape_*`, `Cloth_*` bones.
- Clips (30 fps, snake_case, loops start and end on the same pose): required `idle`, `run`, `jump`, `power_up`, `high_five` (crew only); guards and NPCs per task 011: `idle`, `walk`, `run`, `alert`, `search`, `stunned`, `knocked_out`; villains per tasks 007 to 010 (`gloat`, `panic`, `defeated`, etc.).
- Budgets (section 5): guard at most 25,000 tris (1K texture), crew at most 40,000, one material, at most 80 bones, 4 weights per vertex, about 1.8 m with feet at origin, facing -Z.
- Output: `game/assets/models/<group>/<id>.glb` (`guards/`, `villains/<id>/`, `npcs/<id>/`), animation-only files `<id>_anims.glb`, script under `tools/blender/`, `preview.png`.
- QA with the section 9 checklist.

**Blocked by 030 (design refs first):** tasks 006, 007, 008, 009, 010, 011, 019 (006 and 019 are hero clips and are only blocked for the new characters, not the existing crew; 011 and 031 Part C guards and 007 to 010 villains should use the Meshy GLBs, not box-modelled ones).
