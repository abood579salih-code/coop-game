# Overnight modules: hooks the main thread needs to add

New modules from the "memorable" pass. None is wired into levels yet. Each README has the exact lines; this is the checklist. All hooks are one or two lines on the owning file.

| Module | Folder | Hook (where) |
|---|---|---|
| Caper Awards | `game/awards/` | Create `RunStats` once on the level root; `RunStatsWatcher.attach()`; at run end call `AwardsShow.host_run(stats.snapshot())`, then read `get_results()` for the newspaper/Scrapbook. Stat adds: fusion_system (`fusions_ok/failed`), big_guy bust (`suit_collapses`), revive (`revives_given`), alarm (`alarm_raised`). |
| Monologue | `game/monologue/` | In `guard_setup.gd::_on_caught` call `monologue.start(peer_id, villain_id, traits)` instead of `knock_out()`; guards skip heroes when `distracted_near(pos)`; place `MonologueRescueProp` at the villain TV/console; add a `Monologue` node on every peer. |
| Display jar | `game/jar/` | `JarSystem.new().attach(level_root)` on every peer before `Net.join`; optional `JarStation`; add level to `pets.json level_villains`; consider longer `knock_out()` time. Prop groups: `jar_knockable`, `jar_splashable`, `jar_carryable`. |
| Phone Booth | `game/phone_booth/` | Create `PhoneBoothSession` (+ `PhoneBoothUI.bind`) on all peers; host calls `open(peers, seed, {...})` between floors and `await closed`; apply the results to powers/perks. |
| Villain traits | `game/traits/` | At run start `TraitRoller.roll(villain, heat, seed)` then `journal.setup`; add `VillainJournalUI` and `TraitToast` on every peer; level props call `TraitClueProp.notice()`; systems read `TraitEffects.for_traits()`. |

Known gaps: awards, monologue and traits RPCs have only been unit-tested (no real multi-process scenario; the phone booth now has `pb_two`). Jar has a 2-process scenario (`jar_rescue`). Phone Booth lacks the level-3 power branch picker. Phone Booth keeps copies of two progression JSON files in `game/phone_booth/data/`; re-copy when design data changes (a test guards drift).
| Campaign director | `game/campaign/` | Dryer six: `CampaignState.next_run(Meta.profile())`; briefing `RunBeats.briefing(...)`; after `submit_run` call `RunBeats.receipt(...)` then `CampaignState.pending_ending(p)`; play with `EndingCards.new().play(EndingSequence.cards(id, p, names))`. Needs: Mime cameo calls `CampaignState.set_mime_tipped`; crew-name screen writes `profile["crew_name"]`. |
