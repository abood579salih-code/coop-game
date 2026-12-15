#!/usr/bin/env python3
"""Validate docs/story/data/*.json and render docs/story/SCRIPT.md from it.

Usage: python3 tools/story/render_script.py
Fails (exit 1) on invalid JSON, a line over 90 characters, or a repeated line
(side objectives may repeat between runs).
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "docs" / "story" / "data"
MAX_LEN = 90

SPEAKERS = {"static": "Auntie Static", "benchley": "Benchley", "the_mime": "The Mime", "sir_crumb": "Sir Crumb"}
GROUPS = [
    ("caught", "Caught (Monologue opener)"),
    ("monologue", "Monologue (in order, loops)"),
    ("flattered", "Flattered"),
    ("suspicious", "Notices the stalling"),
    ("tv_gala", "On the lair TVs"),
    ("arrives_home", "Arrives home"),
    ("defeated", "Defeated"),
    ("returns", "Returns (later runs)"),
]

errors = []
seen = {}


def check(text, where, unique=True):
    if len(text) > MAX_LEN:
        errors.append(f"{where}: {len(text)} chars: {text}")
    if unique and text in seen:
        errors.append(f"{where}: repeats {seen[text]}: {text}")
    seen[text] = where


def spoken(lines, where):
    out = []
    for i, line in enumerate(lines):
        check(line["text"], f"{where}[{i}]")
        out.append(f"- **{SPEAKERS.get(line['speaker'], line['speaker'])}:** {line['text']}")
    return out


def main():
    villains = json.loads((DATA / "villains.json").read_text(encoding="utf-8"))["villains"]
    heroes = json.loads((DATA / "heroes.json").read_text(encoding="utf-8"))
    campaign = json.loads((DATA / "campaign.json").read_text(encoding="utf-8"))
    names = {v["id"]: v["name"] for v in villains}
    hero_names = {h["id"]: h["name"] for h in heroes["roster"]}

    md = [
        "# CAPERS: Script",
        "",
        "Generated from `docs/story/data/*.json` by `tools/story/render_script.py`. Edit the JSON, not this file.",
        "",
        "## Mission briefings",
    ]
    for run in campaign["runs"]:
        where = f"run{run['run']}"
        md += ["", f"### Run {run['run']}: {run['level_title']} ({names[run['villain']]})", ""]
        check(run["title_card"], where + ".title_card")
        md.append(f"*Title card:* {run['title_card']}")
        if run.get("rescue"):
            md.append(f"*Rescue:* {hero_names[run['rescue']]}")
        if run.get("briefing_note"):
            md.append(f"*Note:* {run['briefing_note']}")
        md += ["", "**Briefing**"] + spoken(run["briefing"], where + ".briefing")
        md += ["", "**Informant tip**"] + spoken([run["informant_tip"]], where + ".tip")
        md += ["", "**Objectives**", f"- Main: {run['objectives']['main']}"]
        check(run["objectives"]["main"], where + ".main")
        for i, side in enumerate(run["objectives"]["side"]):
            check(side, f"{where}.side[{i}]", unique=False)
            md.append(f"- Side: {side}")
        md += ["", "**Debrief, win**"] + spoken(run["debrief_win"], where + ".win")
        md += ["", "**Debrief, fail**"] + spoken(run["debrief_fail"], where + ".fail")
        if run.get("mime_cameo"):
            md += ["", f"*Hidden Mime cameo:* {run['mime_cameo']}"]

    md += ["", "## Shared lines"]
    for key, lines in campaign["shared_beats"].items():
        md += ["", f"**{key}**"] + spoken(lines, "shared." + key)

    md += ["", "## Villain lines"]
    for v in villains:
        md += ["", f"### {v['name']}", "", f"*{v['one_liner']}*"]
        check(v["one_liner"], v["id"] + ".one_liner")
        for key, title in GROUPS:
            md += ["", f"**{title}**"]
            for i, text in enumerate(v["lines"][key]):
                check(text, f"{v['id']}.{key}[{i}]")
                md.append(f"- {text}")

    md += ["", "## Endings"]
    for e in campaign["endings"]:
        tag = " (proposal)" if e.get("proposal") else ""
        md += ["", f"### {e['name']}{tag}", "", f"*When:* {e['when']}", ""]
        md += [f"{i}. {beat}" for i, beat in enumerate(e["beats"], 1)]
        md += [""] + spoken(e["lines"], "ending." + e["id"])

    for h in heroes["starters"] + heroes["roster"]:
        for key in ("select_quote", "rescue_line"):
            if key in h:
                check(h[key], f"{h['id']}.{key}")
        for i, q in enumerate(h["quotes"]):
            check(q, f"{h['id']}.quotes[{i}]")
    for p in heroes["packages"]:
        check(p["line"], p["id"] + ".line")

    if errors:
        print("\n".join(errors))
        return 1
    (ROOT / "docs" / "story" / "SCRIPT.md").write_text("\n".join(md) + "\n", encoding="utf-8")
    print(f"OK: {len(seen)} lines checked, SCRIPT.md written")
    return 0


if __name__ == "__main__":
    sys.exit(main())
