# CAPERS HUD style v2: "MISPRINT"

Written 2026-12-16 after the owner called the HUD "slop". Based on `before_after/20261216_1400_hud_*.jpg`, `ux/hud_after.jpg`, `ui_theme/hud_example.png`, `UX_DIRECTION.md`, `DIRECTOR_PLAN.md` section 3 and `game/ui/hud/comic.gd`. Nothing here has been built or run yet: positions are for a 1920 x 1080 canvas, and the shaders in section 7 are untested and need one compile pass.
Where this file disagrees with UX_DIRECTION section 2 or DIRECTOR_PLAN section 3 on look, layout or motion, this file wins. Their content rules (one prompt, 2-line captions, 20 px floor, caption timing) stay.

**Why v1 reads as slop.** Navy boxes on a navy world (no separation); the same dot fill on every panel (texture with no meaning); every box an upright rectangle of similar size (no hierarchy); placeholder parts shipped (the "B" portrait square, dashed "+" slots, the word OBJECTIVE, green net debug text); outlined text floating over the world; nothing moves.

## 1. The idea and five rules

**Every HUD piece is a slanted ink plate with one spot-colour plate printed slightly out of register behind it, like a cheap four-colour comic press, and it snaps into register when it arrives.**

1. **Two plates, always.** Face plate (ink or cream) plus an offset plate 6 px right and 6 px down in a flat spot colour. No blur, no gradient, no translucent boxes. The offset colour is the meaning: gold = do this, red = danger, crew colour = that person, cream = neutral.
2. **Everything leans.** Faces skew 0.14 (about 8 degrees, top edge to the right). The only upright shapes are key caps and the hold ring, because they are pictures of real objects.
3. **Ink on the world, colour as the signal.** Faces are near-black ink so they separate from the blue world. Gold appears on at most three things at once: objective noun, the waypoint, the active key. Navy is no longer a HUD colour.
4. **Halftone is a fade, never a fill.** Dots appear only as a gradient bleeding in from the trailing edge of a face (last 40% of its width) and in the danger vignette. No uniform dot grids.
5. **Size is rank.** One element per zone, three ranks: shout (64/40), instruction (32/28/26), label (22/20). If two neighbours are the same rank and size, one of them is wrong or should be deleted.

## 2. Palette

| Token | Hex | Use |
|---|---|---|
| `INK` | `#0a0f24` | Every dark face, all outlines, text on cream and gold |
| `INK_2` | `#1b2244` | Tracks, empty slot face, cooldown face, inactive alarm segment |
| `CREAM` | `#fff4d6` | All text on ink, key caps, power tile face, neutral offset plate |
| `CREAM_SHADE` | `#e0cf9f` | Key cap lip, pressed cream |
| `GOLD` | `#f5b800` | Do-this signal: objective icon block and noun, waypoint, hold ring, ready offset plate, Brenda |
| `GOLD_DEEP` | `#b98500` | Lip and pressed state of gold parts |
| `RED` | `#e63946` | Danger only: alarm segments, vignette, offset plate of blocked and KO states |
| `RED_DEEP` | `#9c1f2b` | Face of any red plate that carries cream text (cream on `RED` fails contrast) |
| `GREEN` | `#6bd968` | The success tick and nothing else |
| `GREY` | `#8d96b5` | Disabled glyphs only, never text the player must read |
| crew x4 | `Mats.PLAYER_COLORS` | Crew strip block, that hero's caption tab, ping ring, chat balloon tail |

`NAVY #0f1a3a` stays in `comic.gd` for menu and pause backdrops only. Text pairs allowed: cream on ink, cream on `RED_DEEP`, ink on cream, ink on gold. Nothing else.

## 3. Type scale

Add one font: **Bowlby One** (OFL) for numerals and stamps. It gives the numbers poster weight that Bangers lacks. Do not add Lilita One, Bungee or DynaPuff.

| Token | px | Font | Role |
|---|---|---|---|
| `T_TITLE` | 64 | Bangers, +3% glyph spacing | Moment cards, KNOCKED OUT, level name stamp. Timer digits use Bowlby One at 64 |
| `T_HEAD` | 40 | Bangers for words, Bowlby One for digits | Cooldown seconds, briefing headers, results |
| `T_CAPTION` | 32 | Nunito, `wght` 800 | Spoken captions only |
| `T_OBJECTIVE` | 28 | Barlow Condensed Bold, caps, +2% spacing | Objective line |
| `T_PROMPT` | 26 | Barlow Condensed Bold, caps | Key glyphs, prompt verb and noun, toasts |
| `T_LABEL` | 22 | Barlow Condensed SemiBold, caps, +4% spacing | Speaker tab, crew names, distances, reason strip, optional objective |
| `T_MIN` | 20 | Barlow Condensed SemiBold, caps | Mouse glyph tab on slots. Nothing smaller exists |

All Barlow and Bangers HUD text gets a faux-italic `FontVariation` (`variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.14, 1), Vector2.ZERO)`, flip the sign if it leans left) so words lean with their plate. Nunito captions stay upright for reading speed. No text outlines anywhere: text sits on a face. Remove theme sizes 15, 16 and 18 (`HudSmallLabel`, `KeyCap`, `HudNetDebug`); retarget 30 to 28, 24 to 26, 72 to 64, 54 to 64.

## 4. The shared plate recipe

One helper, `Comic.plate(face: StringName, accent: Color) -> Control`, replaces `Comic.panel()`. It builds three nodes and every element in section 5 uses it:

```
Plate (Control, mouse IGNORE)
  Offset (Panel)       StyleBoxFlat: bg = accent, skew = (0.14, 0), no border, position = (6, 6), same size as Face
  Face (PanelContainer) StyleBoxFlat below
    Fade (ColorRect)    halftone_fade shader, anchored right, width 40% of Face, show_behind children
    content
```

| StyleBoxFlat property | `PlateInk` | `PlateCream` | `PlateGold` | `PlateDanger` |
|---|---|---|---|---|
| `bg_color` | `INK` (alpha 0.96) | `CREAM` | `GOLD` | `RED_DEEP` |
| `border_width_*` | 0, except `border_width_left = 8` | 3 all sides | 3 all sides | 0, left 8 |
| `border_color` | the accent colour (this is the accent stripe) | `INK` | `INK` | `RED` |
| `skew` | `Vector2(0.14, 0)` | same | same | same |
| `corner_radius_bottom_right` | 14 with `corner_detail = 1` (a cut corner, not a curve) | 14, detail 1 | 0 | 14, detail 1 |
| other corners | 0 | 0 | 0 | 0 |
| `content_margin` l / t / r / b | 24 / 8 / 22 / 10 | 18 / 8 / 18 / 10 | 14 / 6 / 14 / 8 | 24 / 6 / 22 / 8 |
| `anti_aliasing` | true, size 1 | true | true | true |
| `shadow_size` | 0 (the Offset node is the shadow, so it can animate) | 0 | 0 | 0 |

Skew sign: the top edge must sit to the right of the bottom edge. If Godot renders it the other way, negate both the skew and the font transform together. Add `0.07 x height` to the left and right content margins of any face taller than 60 px so text clears the slanted ends.

**Motion vocabulary** (replace the bodies of the helpers in `comic.gd`; keep the names):

| Name | What happens | Timing |
|---|---|---|
| `pop_in` | Face: alpha 0 to 1 and slide 24 px in from its screen edge. Offset plate starts at (16, 16) and lands at (6, 6): the "register snap" | face 140 ms `TRANS_BACK` `EASE_OUT`; offset 220 ms `TRANS_CUBIC` `EASE_OUT`, starts 40 ms late |
| `fade_out` | Offset plate tucks to (0, 0), then face fades and slides 12 px back toward its edge | 60 ms, then 100 ms `EASE_IN` |
| `punch` | Scale 1.12 and back; offset plate kicks to (10, 10) and back | 90 ms out, 130 ms back |
| `slam` | Scale 1.6 to 1.0, offset plate flashes cream for 1 frame, 4 px screen shake | 90 ms `EASE_OUT`, shake 120 ms |
| `jitter` (new) | Offset plate jumps between (6, 6), (9, 4), (4, 8) | every 80 ms while a danger state is active |

Reduce motion: fades only, offset plate fixed at (6, 6), no jitter. Nothing loops outside a danger state.

**Cost budget.** Two rects per plate, about 30 plates worst case. Four shared `ShaderMaterial`s in total (section 7). No `BackBufferCopy`, no `hint_screen_texture`, no blur. Never give each instance its own material unless it needs its own uniform (ring and slot wipe do; the fade does not, apart from `px_size`, which is set once per size class).

## 5. Elements (1920 x 1080; safe margins 64 px sides, 48 px top and bottom)

Zone map: top left objective; top centre alarm, with toasts under it; top right timer; bottom left crew; bottom centre captions; band at y = 760 for prompts with no object; bottom right power tiles. The middle 50% of the screen holds only the reticle, the on-object prompt, the waypoint and pings.

### 5.1 Objective tracker
- **Layout.** Icon block: `PlateGold`, 64 x 64 at (64, 48), walkie icon 40 px in ink. Text plate: `PlateInk`, accent gold, starts at x = 136, y = 48, height 64, width fits text, max 560. One line, `T_OBJECTIVE` cream, with the target noun wrapped in gold (`REACH THE [color=#f5b800]STAFF DOOR[/color]`, RichTextLabel). Distance sits at the right end in `T_LABEL` gold after a 2 px by 28 px cream divider.
- **Optional line.** One only: `PlateInk` with cream accent, at (160, 120), height 36, `T_LABEL` cream, 16 px ink-on-cream checkbox.
- **Always visible.** This overrides DIRECTOR_PLAN 3.5 (collapse after 5 s): the playtest complaint was feeling lost.
- **Change.** Old text plate `fade_out`; new one `pop_in` from the left; icon block `punch`. Done: a green tick replaces the walkie for 600 ms and a 3 px cream strike draws left to right across the text in 180 ms, then swap after 900 ms.
- **Delete** the word OBJECTIVE, the dotted fill, and the small walkie icon beside the header.

### 5.2 Caption box
- **Layout.** `PlateInk`, max width 1000, centred on x = 960, bottom edge at y = 936. Padding 28 horizontal, 16 vertical. Two lines at most, `T_CAPTION` cream, line height 42, so the box is 74 px tall for one line and 116 px for two (top edge y = 820).
- **Speaker.** A tab above the top-left corner: `PlateGold` recipe with the face recoloured to the speaker colour, left edge x = box left + 16, height 34, overlapping the box top by 6 px, name in `T_LABEL` ink. The box's 8 px accent stripe and its offset plate use the same speaker colour. Brenda gold, heroes their crew colour, guards red, system lines cream.
- **No portrait square.** The letter-in-a-box is a placeholder and is removed. A portrait returns only when real 96 px sticker art exists for every speaker.
- **In.** 120 ms fade plus 8 px rise, `TRANS_CUBIC` `EASE_OUT`; the tab arrives 60 ms later with `pop_in`. **Out.** 100 ms fade. Same speaker, next line: text cross-fades in 80 ms and the box only resizes (no re-entry).

### 5.3 Prompt (key glyph + verb, anchored on the object)
- **Key cap.** 48 x 48 (wide keys 106 x 48), upright, `CREAM` face, 3 px ink border, radius 6, 4 px `CREAM_SHADE` lip along the bottom, glyph `T_PROMPT` ink, non-italic. Mouse buttons are the mouse silhouette with the button filled gold.
- **Verb plate.** `PlateInk`, accent gold, height 44, 8 px to the right of the cap, vertically centred on it. Text `T_PROMPT`: verb cream, noun gold (`TAKE` cream, `STRETCH` gold). Two words at most.
- **Anchor.** A 12 px gold diamond pip with 3 px ink outline sits on the object's interaction point. The cap's centre is 64 px above the pip, the group is centred horizontally on it, clamped inside the safe area. Scale 0.8 at 6 m rising to 1.0 at 2 m. Prompts with no object (move, sprint, jump) use the same group centred at (960, 760).
- **In.** `pop_in` (the cap scales 0.85 to 1, the plate slides 16 px out from behind the cap). **Out.** `fade_out`. **Success.** Cap drops 3 px and turns gold for 120 ms, tick for 600 ms, fade 300 ms.
- **Reticle.** A 6 px cream dot with 2 px ink outline replaces the four-tick crosshair. It becomes a 14 px gold ring while an interactable is in range.

### 5.4 Hold ring
A 76 x 76 upright ring centred on the key cap, band 9 px: 5 px gold core inside an ink track (shader 7.2). Fills clockwise from 12 o'clock, linear, over the hold time. Early release drains in 150 ms. Complete: `flash` uniform 0 to 1 to 0 over 80 ms, ring scales to 1.25 and fades over 160 ms, cap plays the success beat. The verb plate does not move during a hold.

### 5.5 Power slots
- **Layout.** Two tiles, 104 x 104, bottom edge y = 1032. Slot 1 at x = 1632, rotated -3 degrees. Slot 2 at x = 1752, rotated +2 degrees. These rotate instead of skewing: they are stickers.
- **Ready.** `CREAM` face, 4 px ink border, radius 10, icon 76 px (ink plus the power's own colour), offset plate gold at (6, 6).
- **Cooldown.** Shader 7.3 overlay darkens the uncharged sector and sweeps clockwise with a gold leading edge; seconds in Bowlby One 40 cream centred (whole seconds; one decimal under 3 s); offset plate turns `INK_2`. Icon stays visible under the shade.
- **Becomes ready.** `punch`, `sheen` uniform 0 to 1 over 240 ms, offset plate cream for 80 ms then gold, gauntlet ding.
- **Active (held or toggled).** Tile lifts 6 px and its offset plate grows to (10, 12).
- **Empty.** `INK_2` face, 3 px ink border, no icon, no dashes, no plus sign, no offset plate.
- **Glyph tab.** 40 x 40 key cap with the mouse glyph, overlapping the tile's top-left corner by 12 px.
- **Name.** Shown once on pickup as a toast (5.8). No permanent label under the tile.
- **Denied press.** Tile shakes 6 px horizontally, 3 cycles in 180 ms, offset plate red for 180 ms.
- **Fusion available.** `PlateGold`, height 48, right edge x = 1856, bottom edge y = 904, text `T_PROMPT` ink: key cap, fusion name, partner name. Both tiles' offset plates turn gold and `jitter`. Remove the trailing bare number.

### 5.6 Alarm meter
- **Layout.** Hidden at alarm 0. Top centre, spanning x = 843 to 1077, y = 48 to 92. Bell block: `PlateDanger` face at 44 x 44 with the bell icon in cream. Then three segments, each 56 x 24, 6 px apart, skew 0.3, vertically centred on the block: off = `INK_2` with 3 px ink border, on = `RED` with 3 px ink border and a cream offset plate at (3, 3).
- **Step up.** The new segment `slam`s, the bell block rotates +12 then -12 degrees over 200 ms, the vignette pulses once.
- **Step down.** The segment drains right to left in 200 ms.
- **Level 3.** All segments pulse at 1 Hz (scale 1.0 to 1.06), the block's offset plate `jitter`s, the vignette holds.
- **In** `pop_in` from the top. **Out** `fade_out`, 3 s after returning to 0.
- **Timer (same family).** Top right, right edge x = 1856, y = 48: `PlateInk`, accent cream, height 72, watch icon 44 px, `M:SS` in Bowlby One 64 cream. Under 0:20: face `RED_DEEP`, accent red, digits `punch` each second.

### 5.7 Crew strip
- **Layout.** Bottom left, rows stack upward from y = 1032, each 44 px tall with 8 px gaps, one per teammate (never the local player). Colour block: 44 x 44, plate recipe with the face in the crew colour, state icon 28 px in ink. Name plate: `PlateInk`, accent crew colour, at x = 112, width 200, name in `T_LABEL` cream, max 12 characters, then two 28 px power icons.
- **States.** Healthy = hero head icon. Carrying = gold diamond icon and gold offset plate. Knocked out = name plate face `RED_DEEP`, revive icon, offset plate red with `jitter`, distance in `T_LABEL` at the row end. In cell = bars icon, name in `GREY`.
- **Visibility.** Rows show on any state change, power use or chat, stay 5 s, then `fade_out`. A knocked-out row never hides.
- **Quick chat lives here.** The line appears as a `PlateCream` balloon attached to the right of that mate's row, x = 328, height 44, max width 360, `T_LABEL` ink, with a 12 px tail in the crew colour pointing at the row. Holds 4 s. The separate left-edge chat feed is deleted.

### 5.8 Toasts and the reason strip
- **Toast.** One at a time, centred on x = 960, top edge y = 112, height 48: a `PlateGold` icon block 48 x 48 plus a `PlateCream` body, `T_PROMPT` ink, max 28 characters (`STRETCH TAKEN`, `FUSION FOUND: POCKET ROCKET`). In: `slam`. Hold 2.2 s. Out: `fade_out`. Queue of 3; older ones are dropped, never stacked.
- **Reason strip.** Explains a blocked prompt. `PlateDanger`, height 36, left-aligned under the verb plate with a 6 px gap, `T_LABEL` cream, max 24 characters (`NEEDS A KEYCARD`, `TOO HEAVY FOR ONE`). The key cap goes `GREY` and the group shakes 4 px, 2 cycles in 120 ms. In: 100 ms slide down 8 px. Holds while the block is true, minimum 1.2 s. Out: 100 ms fade.

### 5.9 Waypoint
- **Marker.** A 44 px gold diamond, 4 px ink outline, 2 px cream keyline outside the ink so it survives dark and bright backgrounds, with the objective's icon 22 px in ink inside. Distance below on a small `PlateInk` (accent gold, height 30, `T_LABEL` cream), 6 px gap.
- **Off screen.** Clamps to an ellipse 64 px inside the safe area; the diamond grows a 16 px point toward the target and the distance plate stays on the inward side.
- **Rules.** Never inside 120 px of screen centre: slide outward along the same direction. Fades to 30% alpha within 6 m when on screen, hidden within 3 m. One gold marker at a time.
- **Motion.** `pop_in` plus one `punch` when the objective changes; one `punch` every 12 s if the player has not moved closer. No bobbing loop.
- **Pings** use the same diamond at 36 px with the pinger's crew colour as fill, and drain with shader 7.2.

### 5.10 Damage and alarm vignette
- **Look.** Shader 7.4 on one full-rect `ColorRect` under every HUD element. It only touches the outer 192 px left and right and 108 px top and bottom: red halftone dots that grow toward the edge and merge at the border. The centre of the screen is never tinted. This replaces the smooth red fog in the `alarm3` and `ko` shots.
- **Amounts.** Alarm 1 and 2: `amount` 0. Alarm step: 0 to 0.5 to 0 in 400 ms. Alarm 3: holds 0.45 to 0.7 at 1 Hz. Hit: 0.9 for 120 ms, then to 0 over 250 ms. Knocked out: holds 0.8 with `tint` set to `INK`, and the world desaturates through the `WorldEnvironment` adjustment (saturation 0.4), not a screen-reading shader.
- **Knocked-out card.** `PlateCream` with red offset plate, centred at (960, 300), `KNOCKED OUT` in `T_TITLE` ink, second line `T_LABEL` with a key cap. In: `slam`.

## 6. What to delete

- The uniform dot fill on every panel, and `Comic.halftone()` as a panel material.
- Navy as a panel colour; rounded and translucent panels (`HudPanel`, `PromptPanel`, pill shapes); the `ComicNavy`, `ComicTight`, `ComicChip` variations once the plates exist.
- The word OBJECTIVE and its small header icon.
- The caption portrait letter square.
- Dashed empty slots, the plus signs, and the permanent SHRINK / STRETCH labels under tiles.
- The top-left `W MOVE` chip position: teaching prompts move to the y = 760 band.
- The left-edge chat feed and its red corner triangles.
- The green `HOST · ping · loss` text in the play view: move it behind a debug key.
- Outlined text floating in the world (`HEAVY LIFTING / Bigger doors`, `PRIZE 14 m`, `GUARD 10 m`, `Pip 6 m`, `HERE 12 m`): each becomes an in-world poster or a diamond with a distance plate.
- The loose `STRETCH CREW2` plate in mid-screen: it becomes a toast.
- The four-tick crosshair.
- The full-screen red fog for alarm and KO.
- Any text under 20 px, grey body text, the arrow-plus-distance widget at the left edge (the clamped waypoint replaces it), and any element shown twice (distance appears on the tracker and the waypoint only).

## 7. Shaders

All `canvas_item`, no screen reads. Files go in `game/ui_theme/shaders/`. The old `halftone.gdshader` is retired; `ring.gdshader` is replaced by 7.2.

**7.1 `halftone_fade.gdshader`** (the `Fade` ColorRect inside a face)
```glsl
shader_type canvas_item;
uniform vec4 dot_color : source_color = vec4(0.96, 0.72, 0.0, 0.22);
uniform vec2 px_size = vec2(220.0, 64.0); // this rect's size in px
uniform float cell = 8.0;
uniform float slant = 0.14;               // same value as the plate skew
void fragment() {
	vec2 p = UV * px_size;
	p.x += (p.y - px_size.y * 0.5) * slant;          // lean with the plate
	mat2 rot = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071));
	vec2 g = fract(rot * p / cell) - 0.5;
	float grow = smoothstep(0.0, 1.0, UV.x);         // no dots at the left, big at the right
	float d = 1.0 - smoothstep(grow * 0.5 - 0.08, grow * 0.5, length(g));
	float inside = step(p.x, px_size.x - px_size.y * slant * 0.5); // stop at the slanted end
	COLOR = vec4(dot_color.rgb, dot_color.a * d * inside * step(0.02, grow));
}
```

**7.2 `hold_ring.gdshader`** (hold ring, ping life, timer ring)
```glsl
shader_type canvas_item;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fill_color : source_color = vec4(0.96, 0.72, 0.0, 1.0);
uniform vec4 track_color : source_color = vec4(0.04, 0.06, 0.14, 0.96);
uniform float inner = 0.76;
void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float t = fract(atan(p.x, -p.y) / TAU);          // 0 at 12 o'clock, clockwise
	float aa = fwidth(r) * 1.5;
	float body = smoothstep(inner - aa, inner, r) * (1.0 - smoothstep(1.0 - aa, 1.0, r));
	float core = smoothstep(inner + 0.05 - aa, inner + 0.05, r) * (1.0 - smoothstep(0.95 - aa, 0.95, r));
	float on = step(t, progress) * core;
	vec3 lit = mix(fill_color.rgb, vec3(1.0, 0.96, 0.84), flash);
	COLOR = vec4(mix(track_color.rgb, lit, on), body * mix(track_color.a, 1.0, on));
}
```

**7.3 `slot_wipe.gdshader`** (ColorRect over a power tile, clipped to the tile)
```glsl
shader_type canvas_item;
uniform float charge : hint_range(0.0, 1.0) = 1.0; // 0 just used, 1 ready
uniform float sheen : hint_range(0.0, 1.0) = 0.0;  // tween 0 to 1 over 240 ms on ready
uniform vec4 shade : source_color = vec4(0.04, 0.06, 0.14, 0.82);
void fragment() {
	vec2 p = UV - 0.5;
	float t = fract(atan(p.x, -p.y) / TAU);
	float busy = step(0.001, charge) * step(charge, 0.999);
	float dark = step(charge, t) * step(charge, 0.999);
	float hand = (1.0 - smoothstep(0.0, 0.012, abs(t - charge))) * busy;
	float band = 1.0 - smoothstep(0.0, 0.12, abs((UV.x + UV.y) * 0.5 - sheen));
	band *= step(0.001, sheen) * step(sheen, 0.999);
	vec4 c = vec4(shade.rgb, shade.a * dark);
	c = mix(c, vec4(0.96, 0.72, 0.0, 1.0), hand);    // gold sweep hand
	COLOR = mix(c, vec4(1.0, 0.96, 0.84, 0.85), band);
}
```

**7.4 `edge_halftone.gdshader`** (damage, alarm and KO vignette; replaces `vignette.gdshader`)
```glsl
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.90, 0.22, 0.27, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec2 px_size = vec2(1920.0, 1080.0);
uniform float cell = 14.0;
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float v = smoothstep(0.80, 1.0, max(q.x, q.y)) * amount; // outer 10% of each side only
	mat2 rot = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071));
	vec2 g = fract(rot * (UV * px_size) / cell) - 0.5;
	float d = 1.0 - smoothstep(v * 0.75 - 0.06, v * 0.75, length(g));
	COLOR = vec4(tint.rgb, d * step(0.01, v) * 0.9);
}
```
Hide the vignette `ColorRect` (`visible = false`) whenever `amount` is 0 so it costs nothing in normal play.

## 8. Build order and proof

1. `comic.gd`: new tokens, `Comic.plate()`, motion bodies, Bowlby One, theme sizes. Then the four shaders.
2. Tracker, prompt with hold ring, caption box (the three things on screen in the first minute).
3. Power tiles, waypoint, toasts and reason strip.
4. Alarm, timer, crew strip with chat, vignette and KO card.
5. Delete section 6, then retake the same 14 shots as `ux/hud_after.jpg`.

Pass test for each shot: every element is a leaning two-plate piece; no dot fill; no navy boxes; gold on at most three things; no text under 20 px or without a face behind it; frame time unchanged with the HUD on and off.
