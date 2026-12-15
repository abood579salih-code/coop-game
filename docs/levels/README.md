# Levels

One design doc (`level_NN_name.md`) and one data file (`level_NN_name.json`) per level.

The JSON is the source of truth: the code thread builds gray-box geometry from it with `LevelBuilder`, and the ASCII maps in the doc are drawn from it.

## Data conventions
- Grid cell = 2 m. Cell `[col, row]`, world `x = col*2+1`, `z = row*2+1`. `+x` east, `+z` south.
- Floors by name: `ground` y=0, `upper` y=6, `roof` y=12.
- `rect` is `[col0, row0, col1, row1]`, inclusive.
- Guard `route` is a list of cells walked in order and looped; `wait_s` keys are `"col,row"`.
- `collapse[]` is a timed script read by the getaway system.

| Level | Villain | Status |
|---|---|---|
| [01 Opening Night](level_01_opening_night.md) | The Collector | Design v1, slice target |
| [02 Borrowed Time](level_02_borrowed_time.md) | Madame Minute | Design v1. New: time zones, Villain ETA clock, Monologue, Speed, Rewind, Echo Army |
| [03 Deep Sleeper](level_03_deep_sleeper.md) | Leviathan | Design v1. New: noise + tilt, rising acid, the Package, villain traits, Last Stand, Gravity, Upside-Down Heist |
