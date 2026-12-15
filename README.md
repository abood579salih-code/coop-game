# CAPERS (working title)

1 to 4 player online co-op superhero heist roguelite, built in Godot 4.8.

- Design: `docs/design/CAPERS_CONTEXT.md` · Gap-filling decisions: `docs/DECISIONS.md`
- Brief for any AI working on this: `docs/MASTER_PROMPT.md` · Code layout: `docs/ARCHITECTURE.md`
- Work for GPT/Codex: `gpt-tasks/README.md`

## Run
Open `game/project.godot` in Godot 4.8. Host: run with `-- --host --port=7777`. Join: `-- --join=<host ip> --port=7777`.
Levels: add `--level=level_01` (Opening Night, the first real level: canisters along the route, plant an escape, vault, 90 s collapse), `--level=slice` (the short loop: street, lair, getaway), `--level=power_lab` (all 6 powers + 3 fusions), `--level=big_guy_lab` (the stacked suit). Example from a terminal in the repo folder:
`godot --path game -- --host --port=7777 --level=slice --name=Kiko` and on a friend's PC `godot --path game -- --join=<host ip> --port=7777 --level=slice --name=Rin` (everyone must pick the same level).

Controls (keyboard + mouse): WASD move, Shift sprint, Space jump, E interact, Left / Right click use power slots 1 / 2, Q drop power / climb out of the Big Guy, F high-five, Middle mouse ping, T quick chat.

Without `--host`/`--join` the main menu opens (name, port, level, Host/Join, Credits). Tests: `tools/run_tests.sh` (needs `godot` on PATH).
