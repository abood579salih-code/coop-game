# game/campaign: the campaign director (story beats and endings)

The retention and nostalgia layer: what run is next, what Auntie Static says before it, Benchley's free trait tip, the receipt after it,
and the four endings with the Scrapbook credits. Everything is pure data plus static functions over the Meta profile Dictionary
(`game/meta/`), so it tests headless and needs no autoload. It does not edit `Meta`, HUD, HQ, levels or the Scrapbook.

![photo card](../../docs/screenshots/campaign/cake_08.png)
![the Mime](../../docs/screenshots/campaign/thank_you_03.png)
![silent](../../docs/screenshots/campaign/big_shush_02.png)

| File | Job |
|---|---|
| `campaign_state.gd` (`CampaignState`) | Run order, Mime unlock, ending resolution, Mime hat tips, crew nostalgia, `context()` for the beats |
| `run_beats.gd` (`RunBeats`) + `beats.json` | `briefing()`, `tip()`, `receipt()`, seeded line selection, placeholder filling, `validate()` |
| `ending_sequence.gd` (`EndingSequence`) + `endings.json` | `cards(ending_id, profile, names)`: story cards, Scrapbook credits run by run, developer card with the crew under it |
| `ending_cards.gd` (`EndingCards`) | CanvasLayer that plays a card list (Bangers headings, polaroids, silent black for the Big Shush). Emits `music_cue(id)`, `finished` |
| `ending_preview.tscn` | Offline preview with a fake crew and drawn photos: `godot --path game res://campaign/ending_preview.tscn -- --ending=cake` (cake, big_shush, thank_you, standing_ovation) |

Test: `game/tests/test_campaign.gd` (auto-picked up by `tools/run_tests.sh`).
Screenshots: `xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --resolution 1280x720 res://campaign/ending_preview.tscn -- --ending=cake --shots=/abs/dir --pick=5,8,11`

## Rules (derived only from the existing profile)

- **Next run** (`CampaignState.next_run(p)` -> `{run, villain, secret, replay, encore, phase}`): the lowest unbeaten of runs 1 to 5 (`villains_beaten`). All five beaten and the Mime locked: `replay_last` (Leviathan again). Mime unlocked and not beaten: run 6, `secret`. Mime beaten: `encore` (run 1, New Game Plus).
- **Run 6 (the Mime) unlocks** when all five are beaten **and** Leviathan was won with no wipe on the way: no lost Leviathan row in `history` before the win that ended the streak. A clean replay after a Cake also unlocks it. No history rows (old saves): the flag `campaign_last_run_wiped` decides. Flag `mime_unlocked` overrides everything.
- **Endings** (`ending_for(p, villain)`, `pending_ending(p)` = the one to play right after the heist just submitted, "" if none or already seen):
  Leviathan win after a wipe on that run = `cake`; clean = `big_shush`. Mime win = `thank_you`, or `standing_ovation` when all five cameo hats were tipped.
- **Mime hat tips** are not in the profile yet (`StoryMime.save_tipped` writes a per-machine ConfigFile). Canonical profile flag: `flags["mime_tipped_<villain id>"]` (e.g. `mime_tipped_gardener`); `mime_tip_<run>` and `mime_tipped_level_0<run>` are read too. Write with `CampaignState.set_mime_tipped(p, run)` then `Meta.save_profile()`.
- **Crew name**: `profile["crew_name"]` (new, forward compatible key, set by the name-your-crew screen), else "the Capers". **Returning crew** = 4 players all in the crew book, last heist at least 6 hours ago. `{runs}` = the smallest personal run count among them.
- A heist counts as "wiped" from `history[].won`. Abandoned runs count as wipes (Meta does the same).

## Beats (`beats.json`)

Per run 1 to 6: `briefing` (7 lines), `tip` (6 wrappers around a clue), `receipt` (6). Variants (6 or more lines each): `first_time`, `returning_crew` ({crew}, {runs}), `after_wipe`, `tipped_mime`, `tipped_all` (run 6), `receipt_wipe`, `tipped_receipt`. Run 6 has its own card-only `after_wipe`, `returning_crew`, `receipt_wipe`. Lines starting `[CARD]` come back with `card: true` (no voice).
A briefing is 1 opener (priority: first_time on run 1, returning_crew, after_wipe, tipped_mime = the previous run's hat; run 6: tipped_all first) plus 2 distinct run lines. A tip is one wrapper plus a clue from `trait_hints` for the trait id. A receipt points at the next villain on a win, the same one after a wipe. Everything is seeded: same `(profile, run)` seed, same lines on every peer. Auntie does not know the Mime is the villain before run 6.

## Hooks (one line each)

```gdscript
# 1. Dryer six "start run": what is next?
var nxt := CampaignState.next_run(Meta.profile())          # {run, villain, secret, phase, ...}

# 2. Pre-run, in the briefing scene (lines are {speaker, text, card}; card = show as handwritten card, play no voice)
var ctx := CampaignState.context(Meta.profile(), nxt.run, player_names)
var seed := RunBeats.make_seed(Meta.profile(), nxt.run)
var lines := RunBeats.briefing(ctx, seed)
#    Benchley's tip, after TraitRoller has rolled the villain's traits (the traits module picks which one to reveal):
var revealed := TraitRoller.reveal_free(traits, run_seed)
var tip := RunBeats.tip(ctx, String(revealed), seed)       # tip.text to show, tip.trait to pass on
journal.reveal_free(StringName(tip.trait))

# 3. After Meta.submit_run(report): the receipt (context for the run just played), then the ending if there is one
var rctx := CampaignState.context(Meta.profile(), run_just_played, player_names)
var receipt := RunBeats.receipt(rctx, report.won, seed)
var ending := CampaignState.pending_ending(Meta.profile())  # "" = none
if ending != "":
    var ec := EndingCards.new(); add_child(ec)
    ec.finished.connect(func(): CampaignState.mark_ending_seen(Meta.profile(), ending); Meta.save_profile(); go_to_hq())
    ec.music_cue.connect(audio_thread_cue_handler)          # cue ids in endings.json _doc
    ec.play(EndingSequence.cards(ending, Meta.profile(), player_names))

# 4. In the Mime's cameo tip handler (levels 1 to 5)
CampaignState.set_mime_tipped(Meta.profile(), run); Meta.save_profile()
```
Order after a heist: awards, newspaper, receipt, (ending if any), HQ. `EndingSequence.cards` also works with `names = []` (uses the crew book).

## Credits roll

Story cards, then one polaroid per heist from `profile.history` + `photos` + `pages` (matched on `run_id`, oldest first, thinned to 16 with first and last kept, "(BUSTED)" on a lost heist), then a developer card with the crew names beneath the developer names, then "THE END". A heist with no photo still shows a Gazette stand-in with its headline; no photos at all gives one joke card. The Big Shush runs the credits silent on black (`credits_music: "silence"`).

## Open questions

- Developer names are a placeholder ("The CAPERS team") in `endings.json` `developer_credits`: who gets credit?
- No audio cues exist yet. Ids used: `party_waltz`, `silence`, `sting_beret`, `coin_clink`, `theme_soft_piano`, `city_roar`, `sting_encore`, `slow_clap`, `theme_full_band`. The audio thread should map them.
- Where does the crew name live? This module reads `profile["crew_name"]`; the name-your-crew screen must write it.
- Mime tips must be copied from the per-machine ConfigFile into profile flags (hook 4), or `standing_ovation` never fires. Tips made on an old save are invisible to this module.
- Should the Big Shush get credits at all? VISION says every ending is followed by them; I made them silent and unplayed music-wise. Cut `credits_silent` handling if it is too long.
- Cake then clean Leviathan replay unlocks the Mime and plays the Big Shush (my reading of "retry the same villain"). STORY.md does not say.
- `history` keeps 400 rows and photos 500; a huge save loses its oldest credits (acceptable).
- `villains.json` bio says the Collector "ran the coat check"; STORY.md says the Mime was the attendant. I followed STORY.md.
