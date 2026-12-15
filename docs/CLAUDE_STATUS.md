# Claude status

| Date | Thread | Work | Owns | Status |
|---|---|---|---|---|
| 2026-12-15 | Compose CAPERS signature soundtrack | Full score built around one main theme (menu, HQ, briefing, per-level stealth/chase, collapse, victory, BUSTED, credits, leitmotifs) | tools/audio/ost/, game/assets/audio/music/ost/ | PAUSED (usage limit), in progress |

Resume note (soundtrack): only tools/audio/ost/engine.py exists so far (score helpers on top of tools/audio/capers_score.py; untested). No cues written or rendered yet.
Setup needed: `apt-get update && apt-get install -y fluidsynth`, `pip install scipy`; soundfont MS Basic.sf3 (MIT) downloads itself to /opt/sf (URL in engine.py).
Plan: theme = rising "D E F" then chromatic slink "A Ab G" (minor, sneaky) / "A G# A B" (major, heroic), tag "prob-ab-ly"; next files theme/cues in tools/audio/ost/, output to game/assets/audio/music/ost/, hook via game/audio/README.md (PR 25) without editing its core files.
