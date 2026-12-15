# CAPERS (working title)

1 to 4 player online co-op superhero heist roguelite, built in Godot 4.8.

- Design: `docs/design/CAPERS_CONTEXT.md` · Gap-filling decisions: `docs/DECISIONS.md`
- Brief for any AI working on this: `docs/MASTER_PROMPT.md` · Code layout: `docs/ARCHITECTURE.md`
- Work for GPT/Codex: `gpt-tasks/README.md`

## Run
Open `game/project.godot` in Godot 4.8. Host: run with `-- --host --port=7777`. Join: `-- --join=<host ip> --port=7777`.
Tests: `tools/run_tests.sh` (needs `godot` on PATH).
