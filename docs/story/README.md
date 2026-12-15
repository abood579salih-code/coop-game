# Story

| File | What it is |
|---|---|
| [`STORY.md`](STORY.md) | Story bible: premise, the plot behind the six villains, bios, hero roster, endings. Start here. |
| [`SCRIPT.md`](SCRIPT.md) | Every line in reading order. Generated, do not edit by hand. |
| [`data/campaign.json`](data/campaign.json) | Per run: title card, briefing, informant tip, objective text, debriefs, endings, shared lines. |
| [`data/villains.json`](data/villains.json) | Villain bios and lines: Monologue, lair TV, arriving home, defeat, return. |
| [`data/heroes.json`](data/heroes.json) | Starter callsigns, rescued roster, side Packages, with quotes. |

## Rules for the data
- `version: 1`, snake_case ids. Villain ids match `docs/progression/data/run_structure.json`; roster heroes carry the matching `meta_id` from `meta_hq.json`.
- Every in-game line is 90 characters or less, the same limit as the GPT writing pack.
- `[CARD] ...` is a handwritten card on screen, not speech. `[text in brackets]` is a caption for silent acting. `REFLECTION: ...` is Count Mirror's reflection speaking.
- `monologue` lines play in order and loop. Other groups are picked at random.
- When the game is ready to load these, copy `data/*.json` to `game/data/story/`.

## Editing
Change the JSON, then run:

```
python3 tools/story/render_script.py
```

It checks the JSON, the 90-character limit and repeated lines, then rewrites `SCRIPT.md`.
