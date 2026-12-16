#!/usr/bin/env python3
"""Turns the logs of tools/playtest/run_playtest.sh into findings.

    python3 tools/playtest/analyze.py /tmp/capers_playtest      -> findings.json + report.md in that folder

Per run folder (meta.json, pN.log JSON lines, pN.out engine output) it checks:
  engine errors/warnings, early exits (crash), route goals that failed, stuck spots, unreachable objectives,
  falls below the floor, standing inside a closed gate (sequence break), host/client position and state desyncs,
  and the run numbers the difficulty work needs (run length, alarm, KOs, collapse time left, carry time).
"""
import glob
import json
import os
import re
import sys
from collections import defaultdict

ERR_RE = re.compile(r"(SCRIPT ERROR|USER ERROR|Parse Error|^ERROR:)")
WARN_RE = re.compile(r"^(WARNING|USER WARNING):")
POS_DESYNC_M = 3.0        # owner vs remote view, after interpolating the owner between its own samples
POS_DESYNC_SAMPLES = 3    # in a row (snapshots are 0.5 s apart)
STATE_DESYNC_SAMPLES = 4  # client state differs from host this many samples in a row (2 s)


def load_log(path):
    out = []
    with open(path, errors="replace") as f:
        for line in f:
            line = line.strip()
            if line.startswith("{"):
                try:
                    out.append(json.loads(line))
                except json.JSONDecodeError:
                    pass
    return out


def cell(pos):
    """2 m grid cell [col, row] + floor, matching docs/levels (x = col*2+1, z = row*2+1)."""
    x, y, z = pos
    fl = "roof" if y > 10 else "upper" if y > 4 else "ground"
    return [int(x // 2), int(z // 2), fl]


def in_cell(pos):
    """Holding cells (lobby, east end): bots caught by guards sit there until someone rescues them."""
    return pos is not None and 68.0 <= pos[0] <= 78.0 and 2.0 <= pos[2] <= 14.0 and pos[1] < 3.0


def finding(sev, kind, run, text, **extra):
    d = {"severity": sev, "kind": kind, "run": run, "text": text}
    d.update(extra)
    return d


def analyze_run(run_dir):
    name = os.path.basename(run_dir.rstrip("/"))
    meta = {}
    if os.path.exists(os.path.join(run_dir, "meta.json")):
        meta = json.load(open(os.path.join(run_dir, "meta.json")))
    roles = meta.get("roles", "").split()
    findings = []
    logs = {}
    for lp in sorted(glob.glob(os.path.join(run_dir, "p*.log"))):
        idx = int(re.findall(r"p(\d+)\.log", lp)[0])
        logs[idx] = load_log(lp)

    # --- engine output --------------------------------------------------------------
    errs = defaultdict(int)
    warns = defaultdict(int)
    for op in sorted(glob.glob(os.path.join(run_dir, "p*.out"))):
        lines = open(op, errors="replace").read().splitlines()
        for i, line in enumerate(lines):
            if ERR_RE.search(line):
                where = lines[i + 1].strip() if i + 1 < len(lines) else ""
                errs[(line.strip()[:220], where[:160])] += 1
            elif WARN_RE.search(line):
                where = lines[i + 1].strip() if i + 1 < len(lines) else ""
                warns[(line.strip()[:220], where[:160])] += 1
    for (msg, where), n in errs.items():
        if "Parse JSON failed" in msg:  # meta_save.gd verifying its temp file: 4 processes share one user:// folder on a test machine
            findings.append(finding("low", "shared_save_race", name, msg + " (4 test processes write the same user://profile)", where=where, count=n))
            continue
        findings.append(finding("high", "engine_error", name, msg, where=where, count=n))
    for (msg, where), n in warns.items():
        findings.append(finding("low", "engine_warning", name, msg, where=where, count=n))

    # --- per process ------------------------------------------------------------------
    peer_of = {}
    for idx, ev in logs.items():
        role = roles[idx] if idx < len(roles) else "?"
        peers = [e["peer"] for e in ev if e.get("name") == "pt_start"]
        peer_of[idx] = peers[0] if peers else None
        names = [e.get("name") for e in ev]
        if "quit" not in names:
            last = ev[-1]["t"] if ev else 0
            findings.append(finding("high", "early_exit", name, f"p{idx} ({role}) stopped logging at t={last}s without a clean quit (crash or hang)"))
        if "pt_start" not in names:
            findings.append(finding("high", "bot_not_started", name, f"p{idx} ({role}) never got a player (no pt_start): join/spawn failed?"))
        assists = [(e["t"], e["data"].get("gate")) for e in ev if e.get("name") == "pt_assist"]
        done_goals = {(e["data"].get("goal")) for e in ev if e.get("name") == "pt_goal_done"}
        for e in ev:
            d = e.get("data", {})
            n = e.get("name")
            if n in ("pt_stuck", "pt_gave_up") and in_cell(d.get("pos")):
                continue  # waiting in a holding cell
            if n == "pt_goal_failed":
                m = re.search(r"stuck at \[([-\d.]+), ([-\d.]+), ([-\d.]+)\]", str(d.get("why")))
                if m and in_cell([float(m.group(i)) for i in (1, 2, 3)]):
                    continue
            if n == "pt_stuck" and not d.get("closed_gate_near") and d.get("goal") in done_goals:
                findings.append(finding("low", "stuck_recovered", name, f"{role} stuck a while going to {d.get('goal')}, then made it", pos=d.get("pos"), cell=cell(d.get("pos")), t=e["t"]))
                continue
            if n == "pt_goal_failed":
                findings.append(finding("medium", "goal_failed", name, f"{role}: {d.get('goal')} failed: {d.get('why')}", t=e["t"]))
            elif n == "pt_stuck" and not d.get("closed_gate_near"):
                findings.append(finding("medium", "stuck", name, f"{role} stuck going to {d.get('goal')}", pos=d.get("pos"), cell=cell(d.get("pos")), aim=d.get("aim"), t=e["t"], phase=d.get("phase")))
            elif n == "pt_gave_up":
                findings.append(finding("medium", "gave_up", name, f"{role} gave up on {d.get('goal')}", pos=d.get("pos"), cell=cell(d.get("pos")), t=e["t"]))
            elif n == "pt_unreachable" and d.get("goal") in done_goals:
                continue
            elif n == "pt_unreachable":
                findings.append(finding("medium", "unreachable", name, f"{role}: navmesh cannot reach {d.get('target')} ({d.get('why', 'gap %s m' % d.get('gap'))})", pos=d.get("from"), t=e["t"]))
            elif n == "pt_reach" and not d.get("ok"):
                findings.append(finding("medium", "objective_off_navmesh", name, f"{d.get('what')} at {d.get('at')}: nearest walkable point {d.get('nav_end')} is {d.get('gap')} m away (use range {d.get('range')} m)", pos=d.get("at")))
            elif n == "pt_below_floor":
                sev = "medium" if d.get("phase") in ("GETAWAY", "LOST") else "high"
                findings.append(finding(sev, "below_floor", name, f"{role} went below the floor (phase {d.get('phase')})", pos=d.get("pos"), cell=cell(d.get("pos")), t=e["t"]))
            elif n == "fell_out":
                findings.append(finding("medium", "fell_out", name, f"peer {d.get('id')} fell out of the level (rescued to spawn)", t=e["t"]))
            elif n == "pt_inside_closed_gate" and any(g == d.get("gate") and 0 <= t - e["t"] < 8 for t, g in assists):
                continue  # jumping against the gate while waiting for the assist teleport
            elif n == "pt_inside_closed_gate":
                findings.append(finding("high", "through_closed_gate", name, f"{role} is inside closed gate '{d.get('gate')}' (got past it without opening it?)", pos=d.get("pos"), cell=cell(d.get("pos")), t=e["t"]))
            elif n == "pt_assist":
                findings.append(finding("info", "assist", name, f"{role} was teleported past closed '{d.get('gate')}' (the step needs a power or item the bots do not script yet)", pos=d.get("from"), t=e["t"]))

    # --- desync -----------------------------------------------------------------------
    snaps = {}  # idx -> list of (unix, data)
    for idx, ev in logs.items():
        snaps[idx] = [(e["data"]["unix"], e["data"]) for e in ev if e.get("name") == "pt_snap"]
    own = {}  # peer id -> list of (unix, pos) from its own process
    for idx, ss in snaps.items():
        pid = str(peer_of.get(idx))
        own[pid] = [(u, d["players"][pid]["pos"]) for u, d in ss if pid in d.get("players", {})]

    def owner_pos(pid, u):
        s = own.get(pid, [])
        for i in range(1, len(s)):
            if s[i - 1][0] <= u <= s[i][0]:
                a, b = s[i - 1], s[i]
                span = b[0] - a[0]
                jump = sum((b[1][k] - a[1][k]) ** 2 for k in range(3)) ** 0.5
                if span <= 0 or jump > 6.0:  # teleport (assist, swap, respawn): skip
                    return None
                f = (u - a[0]) / span
                return [a[1][k] + (b[1][k] - a[1][k]) * f for k in range(3)]
        return None

    for idx, ss in snaps.items():
        me = str(peer_of.get(idx))
        streak = defaultdict(int)
        reported = set()
        for u, d in ss:
            for pid, pdat in d.get("players", {}).items():
                if pid == me:
                    continue
                op = owner_pos(pid, u)
                if op is None:
                    streak[pid] = 0
                    continue
                gap = sum((op[k] - pdat["pos"][k]) ** 2 for k in range(3)) ** 0.5
                if gap > POS_DESYNC_M:
                    streak[pid] += 1
                    if streak[pid] >= POS_DESYNC_SAMPLES and pid not in reported:
                        reported.add(pid)
                        findings.append(finding("high", "position_desync", name,
                            f"p{idx} (peer {me}) sees peer {pid} {gap:.1f} m from where that peer is for {POS_DESYNC_SAMPLES * 0.5:.1f}+ s",
                            pos=[round(x, 1) for x in op], seen_at=pdat["pos"]))
                else:
                    streak[pid] = 0
    host = snaps.get(0, [])
    if host:
        for idx, ss in snaps.items():
            if idx == 0:
                continue
            streak = defaultdict(int)
            done = set()
            for u, d in ss:
                h = min(host, key=lambda x: abs(x[0] - u))
                if abs(h[0] - u) > 0.4:
                    continue
                for key in ("phase", "planted", "gates", "carrier", "alarm"):
                    if d.get(key) != h[1].get(key):
                        streak[key] += 1
                        if streak[key] >= STATE_DESYNC_SAMPLES and key not in done:
                            done.add(key)
                            findings.append(finding("high", "state_desync", name,
                                f"p{idx} disagrees with host on '{key}' for 2+ s: client {d.get(key)!r} vs host {h[1].get(key)!r}"))
                    else:
                        streak[key] = 0

    # --- run numbers ------------------------------------------------------------------
    hev = logs.get(0, [])
    def first(n):
        for e in hev:
            if e.get("name") == n:
                return e
        return None
    stats = {"run": name, "scenario": re.sub(r"_r\d+$", "", name), "roles": roles, "commit": meta.get("commit")}
    lair, grab, ext, exp = first("lair_entered"), first("prize_grabbed"), first("extracted"), first("collapse_expired")
    stats["lair_entered_t"] = lair["t"] if lair else None
    stats["prize_grabbed_t"] = grab["t"] if grab else None
    stats["extracted_t"] = ext["t"] if ext else None
    stats["exit_used"] = ext["data"].get("escape") if ext else None
    end = ext or exp
    stats["result"] = "extracted" if ext else ("collapse_expired" if exp else "unfinished")
    stats["run_length_s"] = round(end["t"] - lair["t"], 1) if (end and lair) else None
    stats["carry_s"] = round(ext["t"] - grab["t"], 1) if (ext and grab) else None
    hs = snaps.get(0, [])
    stats["planted"] = next((d.get("planted") for _, d in reversed(hs) if d.get("planted")), "")
    stats["max_alarm"] = max([d.get("alarm", 0) for _, d in hs] or [0])
    if ext and hs:
        t_unix = hs[0][0] + (ext["t"] - [e for e in hev if e.get("name") == "pt_snap"][0]["t"])
        near = min(hs, key=lambda x: abs(x[0] - t_unix))
        stats["collapse_left_at_extract_s"] = near[1].get("collapse_left")
    allev = [e for ev in logs.values() for e in ev]
    for n in ("guard_spotted", "guard_caught", "revived", "alarm_raised", "laser_triggered", "fusion", "fusion_failed", "fell_out"):
        stats[n] = sum(1 for e in hev if e.get("name") == n)
    stats["knocked_out"] = sum(1 for e in hev if e.get("name") == "ko_state" and e.get("data", {}).get("down"))
    stats["goals_done"] = sum(1 for e in allev if e.get("name") == "pt_goal_done")
    stats["goals_failed"] = sum(1 for e in allev if e.get("name") == "pt_goal_failed")
    stats["assists"] = sum(1 for e in allev if e.get("name") == "pt_assist")
    return findings, stats


SEV_ORDER = {"high": 0, "medium": 1, "low": 2, "info": 3}


def merge(findings):
    """Same kind + same text (or same cell) across runs -> one row with a count."""
    rows = {}
    for f in findings:
        key = (f["kind"], f.get("cell") and tuple(f["cell"]) or re.sub(r"\d+\.\d+", "#", f["text"]))
        if key not in rows:
            rows[key] = dict(f, runs=[f["run"]], count=f.get("count", 1))
        else:
            r = rows[key]
            r["count"] += f.get("count", 1)
            if f["run"] not in r["runs"]:
                r["runs"].append(f["run"])
    return sorted(rows.values(), key=lambda r: (SEV_ORDER[r["severity"]], r["kind"], -r["count"]))


def report(out_dir, rows, stats):
    L = ["# Level 01 playtest: latest run", ""]
    commits = sorted({s.get("commit") or "?" for s in stats})
    L.append(f"Runs: {len(stats)} on commit {', '.join(commits)}. Findings: "
             + ", ".join(f"{sum(1 for r in rows if r['severity'] == s)} {s}" for s in ("high", "medium", "low", "info")))
    L += ["", "## Runs", "", "| run | result | exit | planted | run s | carry s | collapse left | max alarm | KOs | spotted | caught | goals ok/failed | assists |", "|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for s in stats:
        L.append(f"| {s['run']} | {s['result']} | {s['exit_used'] or ''} | {s['planted']} | {s['run_length_s'] or ''} | {s['carry_s'] or ''} | "
                 f"{s.get('collapse_left_at_extract_s', '')} | {s['max_alarm']} | {s['knocked_out']} | {s['guard_spotted']} | {s['guard_caught']} | "
                 f"{s['goals_done']}/{s['goals_failed']} | {s['assists']} |")
    L += ["", "## Findings", ""]
    for r in rows:
        where = ""
        if r.get("pos"):
            where = f" at {r['pos']}" + (f" (cell {r['cell'][0]},{r['cell'][1]} {r['cell'][2]})" if r.get("cell") else "")
        extra = f" `{r['where']}`" if r.get("where") else ""
        L.append(f"- **{r['severity']}** `{r['kind']}` x{r['count']} ({', '.join(r['runs'][:4])}{'...' if len(r['runs']) > 4 else ''}): {r['text']}{where}{extra}")
    open(os.path.join(out_dir, "report.md"), "w").write("\n".join(L) + "\n")


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "/tmp/capers_playtest"
    all_f, all_s = [], []
    for run_dir in sorted(glob.glob(os.path.join(out_dir, "*/"))):
        if not glob.glob(os.path.join(run_dir, "p*.log")):
            continue
        f, s = analyze_run(run_dir)
        all_f += f
        all_s.append(s)
    rows = merge(all_f)
    json.dump({"stats": all_s, "findings": rows}, open(os.path.join(out_dir, "findings.json"), "w"), indent=1)
    report(out_dir, rows, all_s)
    print(open(os.path.join(out_dir, "report.md")).read())


if __name__ == "__main__":
    main()
