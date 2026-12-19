#!/usr/bin/env python3
"""Build the data file for the CAPERS project tracker page (iOS-widget style).

Reads the GitHub repo (PRs, gpt-tasks/, docs/levels/, game/levels/, docs/CLAUDE_STATUS.md)
and writes one JSON file. The tracker page reads that file from the Claude project's files.

Usage:  python3 tools/tracker/build_status.py [out.json]
Default out: /mnt/project-files/tracker/status.json
Numbers that GitHub can't know (test pass count, laptop FPS) live in the file's "manual"
block; edit them there or pass --tests 176/176 --fps 132/104. They survive every rebuild.
"""
import json, os, re, subprocess, sys, base64, datetime, urllib.request

REPO = "abood579salih-code/coop-game"
BRANCH = "claude/project-thread-ruot4w"

def api(path):
    try:
        out = subprocess.run(["gh", "api", path], capture_output=True, text=True, timeout=60)
        if out.returncode == 0:
            return json.loads(out.stdout)
    except FileNotFoundError:
        pass
    req = urllib.request.Request("https://api.github.com/" + path, headers={"Accept": "application/vnd.github+json"})
    tok = os.environ.get("GITHUB_TOKEN")
    if tok:
        req.add_header("Authorization", "Bearer " + tok)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.load(r)
    except Exception:
        return None

def ls(path):
    d = api(f"repos/{REPO}/contents/{path}?ref={BRANCH}")
    return d if isinstance(d, list) else []

def read(path):
    d = api(f"repos/{REPO}/contents/{path}?ref={BRANCH}")
    if isinstance(d, dict) and d.get("content"):
        return base64.b64decode(d["content"]).decode("utf-8", "replace")
    return ""

def who(ref):
    return "gpt" if ref.startswith(("codex/", "gpt/")) else "claude"

def prs():
    out = []
    for page in (1, 2, 3):
        batch = api(f"repos/{REPO}/pulls?state=all&per_page=100&page={page}") or []
        for p in batch:
            state = "merged" if p.get("merged_at") else p["state"]
            out.append({"n": p["number"], "title": p["title"], "state": state, "draft": p.get("draft", False),
                        "who": who(p["head"]["ref"]), "updated": p["updated_at"], "url": p["html_url"]})
        if len(batch) < 100:
            break
    return out

def gpt_tasks():
    tasks = []
    for f in sorted(ls("gpt-tasks/tasks"), key=lambda f: f["name"]):
        if not f["name"].endswith(".md"):
            continue
        text = read(f"gpt-tasks/tasks/{f['name']}")
        status = (re.search(r"^Status:\s*(.+)$", text, re.M) or [None, "TODO"])[1].strip()
        title = (re.search(r"^#\s*\d+\s*[:·-]\s*(.+)$", text, re.M) or [None, f["name"][4:-3].replace("-", " ")])[1].strip()
        tasks.append({"id": f["name"][:3], "title": title, "status": status})
    return tasks

def claude_jobs():
    text = read("docs/CLAUDE_STATUS.md")
    jobs = []
    for line in text.splitlines():
        s = line.strip()
        if s.startswith("|"):
            cells = [c.strip() for c in s.strip("|").split("|")]
            if not cells or set("".join(cells)) <= set("-: ") or cells[0].lower() in ("date", "when"):
                continue
        elif s.startswith(("- ", "* ")):
            cells = [c.strip() for c in re.split(r"\s+[|·]\s+|\s+—\s+|;\s+", s[2:])]
        else:
            continue
        cells += [""] * (5 - len(cells))
        jobs.append({"date": cells[0], "thread": cells[1], "work": cells[2], "owns": cells[3],
                     "status": " ".join(c for c in cells[4:] if c)})
    return jobs

def levels(pr_list):
    names = {}
    for f in ls("docs/levels"):
        m = re.match(r"level_(\d\d)_(.+)\.json$", f["name"])
        if m:
            names[int(m[1])] = m[2].replace("_", " ").title()
    built = {f["name"] for f in ls("game/levels") if f["type"] == "dir"}
    out = []
    for n in sorted(names):
        greybox, pr = ("merged", None) if f"level_{n:02d}" in built else ("none", None)
        if greybox == "none":
            for p in pr_list:
                if p["state"] == "open" and re.search(rf"\blevel\s*0?{n}\b", p["title"], re.I) and \
                        re.search(r"greybox|blockout|playable|loop", p["title"], re.I):
                    greybox, pr = "pr", p["n"]
                    break
        out.append({"n": n, "name": names[n], "design": True, "greybox": greybox, "pr": pr})
    return out

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out = args[0] if args else "/mnt/project-files/tracker/status.json"
    manual = {"tests": {"passed": None, "total": None, "when": None},
              "fps": {"avg": None, "low1": None, "when": None}}
    if os.path.exists(out):
        try:
            manual = json.load(open(out)).get("manual", manual)
        except Exception:
            pass
    today = datetime.date.today().isoformat()
    for a in sys.argv[1:]:
        if a.startswith("--tests="):
            p, t = a[8:].split("/"); manual["tests"] = {"passed": int(p), "total": int(t), "when": today}
        if a.startswith("--fps="):
            av, lo = a[6:].split("/"); manual["fps"] = {"avg": float(av), "low1": float(lo), "when": today}
    pr_list = prs()
    data = {"generated_at": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),
            "repo": REPO, "branch": BRANCH, "prs": pr_list, "gpt_tasks": gpt_tasks(),
            "claude_jobs": claude_jobs(), "levels": levels(pr_list), "manual": manual}
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    with open(out, "w") as f:
        json.dump(data, f, indent=1)
    print(f"wrote {out}: {len(pr_list)} PRs, {len(data['gpt_tasks'])} GPT tasks, "
          f"{len(data['claude_jobs'])} Claude jobs, {len(data['levels'])} levels")

if __name__ == "__main__":
    main()
