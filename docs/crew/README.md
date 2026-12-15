# CAPERS playable Meshy crew

[Before pickup](base.png) / [Two powers](charged.png) / [Rear view](rear.png) /
[High five](fusion.png) / [Running](run.png) / [Heavy transformation](heavy-transformation.mp4)

![Charged crew](charged.png)

## Integration for Claude

Merge this branch into the gameplay branch. It supersedes the prototype player
changes in PRs #1 and #8. It runs without the static art in #17.
The player scene retains Body as the scale, knockout and disguise pivot.
The existing color_index selects Showoff, Heavy, Menace or Professional.
No new replicated fields or gameplay stats are required.

- Right arm follows power_slots[0], left follows power_slots[1]. Use the normal
  give_power and clear_power methods. Replacing a slot updates its gauntlet and
  half of the back badge. Empty halves are gold. Both filled halves pulse.
- The first pickup triggers power_up. Showoff gains a chin guard and racing
  streamers, Heavy gets shoulder armor and eight spring-driven locs, Menace gets
  a spiked hood, and Professional gains the second half of her cape.
  Last drop reverses the gear. Heavy's beanie returns. Hair and cape are
  visual additions over the original mesh, with no cloth collision.
- PowerController.fusion_def drives the high-five animation and temporary halo.
  The six shipped powers and three fusion IDs are covered. Extra gauntlet designs
  are cosmetic only. Future gameplay still needs power definitions.
- Keep slot assignments and fusion events authoritative. Late-joining players
  get current slots. Existing fusion events are not replayed for a late join.

## Pipeline and checks

The self-contained GLBs have 19 bones, five clips, 38k triangles and embedded
2K textures each. Godot generates lower-detail body meshes and extracts WebP
sidecars during import. The game does not read Downloads or require Blender.
To regenerate the GLBs, place the static files from PR #17 under art/meshy/static
and run Blender 4.5 with the first command. The others use Godot 4.8.

    blender -b -P tools/blender/rig_meshy.py
    godot --headless --path game --import
    godot --headless --path game --script res://tests/test_meshy_crew.gd
    godot --path game --fixed-fps 24 --script res://tests/test_meshy_crew.gd -- --crew-preview --hair-film

The test checks LOD generation, skin, clip playback, pickups, duplicate slots,
removals, loc deployment, restoration and fusion expiry. The preview command
writes screenshots and 96 Heavy frames here. The rendered preview uses the
compatibility renderer. Check the full Forward+ scene on target hardware before
claiming a frame-rate budget. Procedural skin weights and simplified fingers
can show creasing at extreme poses. Showoff's original facial texture remains
under the visor and powered mask. Verify Meshy attribution before release.
