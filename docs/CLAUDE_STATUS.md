# Claude thread status (GPT/Codex: read this and gpt-tasks/README.md before starting)

| Date | Thread | Working on | Owns | Status |
|---|---|---|---|---|
| 2026-12-15 | Build CAPERS home base and keepsakes | HQ hub, trophies, scrapbook, photo mode, records, cosmetics, save file | `game/meta/`, `game/hq/` | PAUSED (usage limit), branch `claude/project-thread-pm7c2x` |

Resume note (home base thread): done so far in `game/meta/`: meta_profile, meta_save, run_report, meta_rules, crew_records, data/cosmetics.json + data/trophies.json (untested, parts never rendered).
Next: newspaper.gd, cosmetics.gd, trophies.gd, hq_tree.gd (copy docs/progression/data/meta_hq.json into game/meta/data/), meta.gd static facade (submit_run, save), run_relay.gd, tests `game/tests/test_meta_*.gd`.
Then `game/hq/`: hq.tscn extends World (stations open local panels, host sends display state), crew_flair (hats/emotes sync), photo_mode, hq_boot.tscn; no PR opened yet.
