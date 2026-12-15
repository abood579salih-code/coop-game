# Project tracker (iOS-widget dashboard)

Page: https://claude.ai/artifact/NGneVGMP6gWhUM3sk94j7M (private to the owner until shared).

- `build_status.py` reads GitHub (PRs, `gpt-tasks/tasks/`, `docs/levels/`, `game/levels/`, `docs/CLAUDE_STATUS.md`) and writes `/mnt/project-files/tracker/status.json`.
- The page reads that file live from the Claude project's files (refreshes every 2 min) and falls back to the snapshot baked into it.
- Claude threads: run `python3 tools/tracker/build_status.py` after you update `docs/CLAUDE_STATUS.md`.
- Record numbers GitHub can't know: `--tests=PASSED/TOTAL` after `tools/run_tests.sh`, `--fps=AVG/LOW1` after the laptop's `tools\run_perf.bat`. They are kept across rebuilds.
- `page_template.html` is the page source; `__SNAP__` is replaced by the JSON snapshot when republishing.
