Status: IN PROGRESS (codex)

# 005: Comedy writing pack

**Why:** "every run makes a story". Lines must be short, funny, and work out of context. Original jokes only. Tone: Saturday-morning cartoon meets heist movie, never mean.

**Make these JSON files** in `game/data/writing/` (UTF-8, arrays of objects as shown):

1. `big_guy_head_lines.json`: 40 things the Big Guy's Head can say to guards, each `{ "id", "text", "suspicion_delta" }` (-10 convincing to +25 very suspicious). Mix of smooth, awkward and disastrous.
2. `guard_reactions.json`: 30 guard replies `{ "id", "mood": "fooled|unsure|alarmed", "text" }`.
3. `monologue_prompts.json`: 30 flattering prompts the caught player can pick to keep the villain talking, `{ "id", "text", "seconds_bought": 3-12, "villain_reply" }`, plus 10 that backfire (`seconds_bought` negative).
4. `headlines.json`: newspaper headline templates for the end-of-run front page with slots like `{package}`, `{villain}`, `{power_left_behind}`, `{escape}`, `{city_opinion}`. 60 templates tagged by outcome: `clean_win`, `messy_win`, `last_stand`, `wipe`, `package_left`, `greedy`.
5. `quick_chat.json`: 16 short ping/quick-chat lines for players without voice ("Vent here!", "Big Guy needs a Hat!").

**Done when:** valid JSON, no repeats, every line under 90 characters, read aloud they get at least a smile.
