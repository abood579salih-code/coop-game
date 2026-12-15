# CAPERS crew and costume handoff

The player approved [this lineup](crew.png) and the [costume study](power-upgrades.png).
The varsity hero now has locs under a removable knit beanie. He is distinct from
the stacked Big Guy disguise. This crew supersedes the palette prototype in PR #1.

## In the build

[Front render](lineup.png) / [Chase view](rear.png) / [Heavy before and after](heavy.png)

The existing zero-based player color index selects Showoff, Heavy, Menace or
Professional, in that order. We use the same collision shape and replicated
fields for everyone. All four GLBs provide idle, run, jump and high_five.
Locomotion plays locally. The high_five clip is available for the fusion system.
Heavy's Beanie mesh hides on pickup and returns after the last drop, including
when starting with occupied slots. His locs are part of the base mesh.

## Next steps for Claude

Use the existing CrewVisual refresh_outfit hook on spawn and power_slots_changed.
A power should change what teammates see on the hero who carries it.
Slot 0 dresses the right arm and slot 1 the left. Preserve the rest of each
outfit and remove only the dropped slot's effect. A duplicate power can dress
both arms. Keep the effects visible from behind.

- Doodle adds a graffiti monster sleeve and marker nibs around the cuff.
- Phase adds cyan ghost contours and translucent ribbons.
- During a successful fusion, temporarily layer a shared effect on both heroes.
  Clear it on expiry and keep the current slot outfits underneath.
- Use the authoritative slots and fusion timing. Cosmetic state needs no new RPC.
  Keep the outfit during knockout unless the host actually clears the powers.

Sleeve upgrades and fusion effects are design proposals. Only the Heavy's beanie
transition is implemented so far. Doodle and Phase together illustrate two
occupied slots and do not establish a fusion recipe.

## Rebuild and check

From the project root with Blender 4.5 LTS and Godot 4.8 on PATH, run

    blender -b -P tools/blender/make_crew.py
    blender -b -P tools/blender/preview_crew.py
    blender -b -P tools/blender/preview_crew.py -- rear
    blender -b -P tools/blender/preview_crew.py -- heavy
    godot --headless --path game --import
    godot --headless --path game --script res://tests/test_crew.gd

The detailed crew replaces the old 4k target with 9,908 / 29,714 / 26,395 /
14,456 triangles respectively at full detail. Godot generates mesh LODs.
Check the full scene on target hardware before locking the budget. These are
stylized segmented rigs with simplified faces, hands and cloth.
