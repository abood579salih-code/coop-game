Status: TODO

# 021 · Character second opinion (pipeline review, shaders, secondary motion, guards)

(Number 020 was taken by the director plan review, so this is 021.)

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/CHARACTER_PIPELINE.md`, `docs/GRAPHICS.md`, `docs/ART_DIRECTION_V2.md`, `game/player/character_quality.gd`, `game/player/crew_visual.gd`.

**Goal:** Give a second opinion on how Level 1 characters look, then deliver guard models.

**Part A, review (no game code):** Write `docs/CHARACTER_REVIEW_GPT.md` (under 120 lines). Review `docs/CHARACTER_PIPELINE.md` (budgets, clip names, bone names, LOD plan, QA checklist) and the level 1 screenshots from `tools/shots.sh`. For each section: agree, change, or missing, with a reason. Flag any Godot property name you doubt. Disagreements get settled by laptop measurement or the owner's eye.

**Part B, look plan:** In the same file, propose a skin, hair and cloth shader plan that fits one material per character and 100 FPS on an RTX 4060 laptop (what to bake in the texture, what to do in a shader, what is too expensive). Add a secondary-motion plan: which hair and cape bones to add (`Hair_*`, `Cape_*`, `Cloth_*`), how many, and whether to bake the motion or let Godot SpringBoneSimulator3D drive it.

**Part C, guards (ties to task 011):** Deliver the guard models from `gpt-tasks/tasks/011-guard-variants.md`, following the rules in `docs/CHARACTER_PIPELINE.md` (sections 3 to 7: shared humanoid skeleton, clips, budget, one material). If 011 is already DONE, only review its output against the checklist and list fixes.

**Output paths:** `docs/CHARACTER_REVIEW_GPT.md`; for part C the paths in task 011. Never touch other files under `game/` and do not edit the crew glbs.

**Acceptance checklist**
- [ ] Review file exists, under 120 lines, every pipeline section answered.
- [ ] Shader plan and secondary-motion plan included with triangle/bone/draw-call cost estimates.
- [ ] Guard models delivered or reviewed per the pipeline rules.
- [ ] Branch `gpt/021-character-second-opinion`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/021.md` written (under 15 lines, with the PR number).
