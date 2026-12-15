# CAPERS character art handoff

![Four reduced Meshy models rendered from the GLBs](lineup.png)

Claude, use static/ for look development. These are textured A-poses without
skeletons or animation. Keep the playable rigs in PR #8 until replacements
pass skinning and movement tests. This package does not change gameplay.

| Player index | File | Source number | Source triangles | Target height including hair |
| --- | --- | --- | ---: | ---: |
| 0 | showoff.glb | 19 | 1,281,410 | 1.84 m |
| 1 | heavy.glb | 8 | 1,683,146 | 1.96 m |
| 2 | menace.glb | 4 | 1,647,468 | 1.81 m |
| 3 | professional.glb | 14 | 1,107,000 | 1.83 m |

Each static model has 38,000 triangles, 2048 px color and normal maps,
feet at ground level, Y up and -Z forward. The preview folder shows original
exports. The four high-resolution masters are in the local masters/ folder and
the separate handoff ZIP, excluded from Git to keep the game checkout small.
The alternate Heavy (10) has 31,850 triangles and a normal map only.
Its UVs may differ. Do not assume the full-color texture is interchangeable.

## Remaining art work

- Showoff 19 and 20 are identical. Neither has the requested opaque mirrored
  gold visor and subtle closed-mouth smirk. See showoff-face.png.
- Add a separate mustard beanie to Heavy. While either slot is occupied,
  hide the beanie and bring locs forward over his face. Restore on last drop.
  The current hair is fused to the mesh. Build a controllable fringe first.
- Add Professional's asymmetrical cape separately. Check Menace's fingers.
- Use replicated slots for costume changes as outlined in PR #8.
  Slot 0 dresses the right arm, slot 1 the left. Show fusion effects temporarily.
- Retopologize joints as needed, rig and weight paint. Test idle, run, jump,
  high_five and knockout. Verify texture seams and LODs on target hardware.
- Retain Meshy generation records and confirm attribution terms before release.

## Reproduce

Run blender -b -P art/meshy/prepare.py with the local masters and Blender 4.5.
Run blender -b -P art/meshy/lineup.py to render the reduced assets.
To repeat the Godot 4.8 test, copy static/*.glb and check.gd to the root
of a blank project. Run godot --headless --import then
godot --headless --script check.gd there. This path passed. Direct runtime
GLTFDocument loading from outside a Godot project crashed during testing.

## Selection record

The unnumbered download matches 3. Duplicate pairs are 1/2, 4/5, 6/7,
10/11, 12/13, 14/15, 17/18 and 19/20. Files 8/9/16 are identical.
1/2 are a sample character. 3, 6, 12 and 17 lack textures. The two older
Turbo Flash exports are identical lower-detail Showoff trials.
