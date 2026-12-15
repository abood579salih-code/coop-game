# Morning report: "Make CAPERS memorable" overnight pass

Written 2026-12-15 night. Updated as work lands.

## What changed
- `docs/design/VISION.md`: what makes CAPERS unforgettable (hummable theme, the high-five, newspaper + Scrapbook, awards, the laundromat home, the Mime) and a prioritised backlog with owners.
- New modules, each in its own folder with tests and a README (all unwired, see `docs/design/HOOKS.md`):
  - `game/awards/`: Caper Awards (30 awards, awards show).
  - `game/monologue/`: flatter the villain to keep him talking.
  - `game/jar/`: downed hero in a jar, plays the villain's cat/goldfish/vacuum.
  - `game/phone_booth/`: between-floors perk picks and power levelling.
  - `game/traits/`: villain traits, clues, shared Villain Journal.
- `gpt-tasks/tasks/017-pets-jar-art.md`: art for pets and jar.
- Soundtrack, visual identity/big moments and HQ/Scrapbook are owned by three other overnight threads.

## Play / check first
1. Previews (run in the Godot editor or `godot --path game res://<folder>/<name>_preview.tscn`): `awards/awards_preview`, `monologue/monologue_preview`, `jar/jar_lab`, `phone_booth/phone_booth_preview`, `traits/journal_preview`. Screenshots are in `docs/screenshots/`.
2. Nothing here changes how Level 01 plays until the main thread adds the hooks.

## Decisions waiting for you
- Phone Booth cursed-power price (placeholder 20 Juice) and perk rarity weights (70/25/5).
- Monologue patience numbers (start 70, drain 4/s) are guesses; they need a playtest.
- Villain trait rules (1 trait at heat 0-1, 2 at 2-3, 3 at 4+).
- Whether the Mime tip-hat stays silent with no popup (recommended).

## Not verified
RPC paths of awards, monologue, phone booth and traits were only unit-tested; only the jar has a real 2-process scenario. Phone Booth has no level-3 branch picker yet.
