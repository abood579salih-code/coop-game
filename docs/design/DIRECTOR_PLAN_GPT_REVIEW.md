# CAPERS director review · 020

Reviewed the Godot game at `ea45d4a` against the director plan, `docs/UX_DIRECTION.md` and Art Direction V2. The browser game is separate. These are design calls for the director to fold into the plan. No laptop timing results are implied.

## 1. Lighting · bake the museum shell offline

Keep JSON authoritative for gameplay. Generate a deterministic visual shell from the same revision, unwrap UV2 and bake LightmapGI offline for Level 1. Use probes for moving crew and guards, direct light for alarms, and no overlapping VoxelGI on that shell. Keep the current lighting fallback until the pilot passes.

- **Why** — fixed architecture benefits from stable contact shadows and indirect colour. Offline work adds a scene exporter, UV checks, bake time and downloadable lightmaps. It moves expensive work out of co-op join and restart. Cache by geometry, material, light and generator revision. Fail validation on an outdated bake.
- Runtime VoxelGI avoids a lightmap download and handles changing light better. It still needs loaded geometry, voxelization time and GPU memory. A 40 m wing at 128 samples gives 31 cm cells. Thin dividers can leak. Inspect the vault corridor and atrium boundary together.
- **Change my mind** if a packaged Forward+ build can bake one representative wing without delaying ready-up, stalling a reconnect or leaking through doors, while the offline version exceeds the agreed patch budget. Compare cold and warm load seconds, compressed install delta, peak VRAM and GPU time. Record the cost of rebaking after moving one doorway.

## 2. Animation · keep the CC0 base and author contact-heavy actions

The four `crew_locomotion_<hero>.res` libraries already exist. Keep the [Quaternius CC0 set](https://quaternius.com/packs/universalanimationlibrary.html) and the existing retargeter for repetitive locomotion. Preserve licence provenance. [Adobe’s Mixamo FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html) permits royalty-free game use. I would require separate confirmation of raw redistribution rights before committing editable Mixamo sources to a public repository.

- **Why** — spend animator time on the heavy’s weight transfer, the showoff’s stop, shared hand contacts, mantling and recovery. Give the movement controller ownership of travel. Fit cycle rate to measured floor speed. Pin the supporting foot only during its planted interval and release before toe-off.
- **Change my mind** per clip if a retargeted pass still drifts more than 3 cm during stance or misses a grip by more than 5 cm after one correction. These are proposed review thresholds. Scrub every body type through starts, sharp reversals, stairs and packet correction before replacing a whole library.

## 3. Style · a painted crime caper

| Direction | Visual rule | Main risk |
|---|---|---|
| Museum noir | Pools of warm light, muted materials, almost invisible rim | Dark teammates blend into guards |
| Painted crime caper | Architectural PBR, strong crew silhouettes, graphic impact frames | A constant luminous rim flattens costume detail |
| Printed comic | Dark contours on every object and broad halftone shadows | Railings crawl in motion and faces lose detail |

**Pick the middle direction.** Start with no room-wide ink or gameplay dots. Try a one-output-pixel silhouette on the crew only, with a restrained rim where costume and background meet. Reserve a short halftone burst for a successful fusion or a result card. Keep captions clear.

**Why** — the player should notice a partner stepping into danger before noticing the finish. The existing `rim_overlay.gdshader` adds Fresnel light. It cannot specify a contour width in pixels. `screen_finish.gdshader` has grain, vignette, aberration and alarm controls. It has no halftone uniform. Budget any new contour pass separately.

**Change my mind** if blind comparisons at 20 m in the darkest room show equal recognition with the rim alone. Drop the extra pass then. If uniforms still merge, adjust local light and value contrast first.

## 4. Resolution · test against the actual High preset

Start at native TAA for 1080p. At 1440p and 2560×1600 try FSR2 at 0.77 first. Keep the current High setting of 0.667 as the performance baseline. The suggested defaults are conditional on the frame budget.

**Why** — 0.77 at 1080p starts around 1478×832. Thin wires and silhouettes have fewer samples before reconstruction. At 1440p it starts around 1971×1109. Include FSR2 at 1.0 as a same-resolution temporal comparison. Verify effective viewport scale and active scaler after preset and AA overrides. The current settings code disables TAA while FSR2 runs.

**Change my mind** if another option preserves moving edges more consistently within budget. Replay the same pan past railings, a sprint across reflective glass and an abrupt turn behind a teammate. Look for disocclusion trails, missing wires, sharpening halos and shimmering hair. Compare moving footage as well as matched frames. Keep HUD at display resolution. Check 16:10 framing for cropped prompts.

## 5. Teaching · let the gate coach, then get to fusion

Keep one sprint attempt with a visible finish line and automatic recovery. The current tutorial already measures grounded speed of at least 7 m/s for 0.6 s and supports rescue. Preserve the latch. The proposed extra one-second intensity test risks rejecting a short successful crossing.

- First minute target — skippable setup, move and look, jump, then sprint down a straight lane. Start feedback on acceleration. If the player misses, hold the gate open for the next attempt, show the bound input and keep the group together. Log assisted completion separately.
- Next teach only the interaction needed to acquire a sample. Offer a partner at the buzzer immediately for solo play. Move optional badge flavour and stealth practice after the first fusion, retaining any required access interaction before the vent. Keep the getaway as the combined test.
- **Why** — the payoff is doing something together. Reordering UI text alone cannot move the event. Check the host’s vent prerequisite, buzzer flag and delayed BUDDY rescue. Retain a fallback for dropped partners.
- **Change my mind** if new pairs reach fusion sooner but cannot repeat sprint or identify who triggered fusion. Compare time to first shared effect, unassisted repeat success and idle time for the waiting player.

## Release risks and missing checks

- A 100 FPS frame is 10 ms. Track CPU and GPU separately and capture presented frame times. The proposed 5 ms CPU and 8.5 ms GPU targets leave little room for synchronization spikes. Averages can hide missed frames.
- Test plugged-in on the target laptop after thermal warm-up. Use three identical runs of quiet arrival, four-player alarm and simultaneous fusion. Record power mode, driver, resolution, p50/p95/p99 frame time, VRAM, draw calls and shadow casters. Separate cold shader compilation from steady play. Require p95 at or below 10 ms and report p99 spikes independently.
- Test lighting, glass overdraw, outlines and fog one at a time, then together. At distance verify exactly one model LOD is active. Check moving gates for stale occlusion and four players for stacked transparent effects.
- Godot 4.8 headless reflection confirmed `VoxelGI.size`, `subdiv`, `SUBDIV_128`, `bake` and both project keys under `rendering/global_illumination/` named in §2. The unresolved question is exported runtime bake behaviour, including mesh availability and resulting light. Method presence alone cannot settle it.
- The current walk test uses 10 m displacement. The plan proposes 5 m plus a 30° look. Avoid blocking controller or accessibility users on a mouse-specific gesture. Verify remapping, hold/toggle sprint and late-join state before changing the tutorial order.
