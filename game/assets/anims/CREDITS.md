# Animation credits and licences

## Quaternius, Universal Animation Library 1 and 2 (Standard), CC0 1.0

`crew_locomotion_{showoff,heavy,menace,professional}.res` hold clips by **Quaternius** (https://quaternius.com,
pack pages https://quaternius.com/packs/universalanimationlibrary.html and
https://quaternius.com/packs/universalanimationlibrary2.html), retargeted onto the 19-bone crew rig by
`tools/anim/retarget_ual.gd`. Licence: **CC0 1.0 Universal** (public domain dedication,
https://creativecommons.org/publicdomain/zero/1.0/). No attribution required; credit is given anyway.

Licence verification (2026-12-16, read from the downloaded copy, not from memory):
- Files taken from the GitHub mirror `IAFahim/humanoid-clips` (https://github.com/IAFahim/humanoid-clips),
  `com.humanoid.clips/Models/UAL1_Standard.fbx` and `UAL2_Standard.fbx`
  (quaternius.com and itch.io are not reachable from the build container).
- That repo's `LICENSE.md` says: "The animation clips and models in `Models/` are by Quaternius, from the Universal
  Animation Library and the Universal Animation Library 2 (Standard editions), released under CC0 1.0 Universal
  (public domain dedication): https://creativecommons.org/publicdomain/zero/1.0/"
- A second mirror of the same pack, `J-Ponzo/gltf-universal-animation-library`, ships the full CC0 1.0 legal code
  as `LICENSE` and its README says "This pack is licensed under CC0 1.0" and "It was created by @Quaternius."

Only these clips were taken (renamed): Walk -> walk, Jog_Fwd -> jog, Sprint -> sprint, Crouch_Idle -> crouch_idle,
Crouch_Fwd -> crouch_walk, Jump_Start (0.07-0.8 s) -> jump_start, Jump -> fall, Jump_Land (0-0.9 s) -> land_hard
(UAL1), Slide -> slide (UAL2). The FBX files themselves are not in the repo.
