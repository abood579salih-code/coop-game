#!/usr/bin/env python3
"""CAPERS OST, set B: stealth layers (museum, clock, kaiju), chase, collapse, kaiju escape.
Run: python3 tools/audio/ost/cues_b.py [cue ...]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import engine as E
from theme import *

E.REPORT = os.path.join(HERE, "report_b.json")
ORCHHIT, DRUM = 55, E.DRUMS

_polish = E.polish


def polish_loop(y):
    """Same master EQ, but filtered on a 3x tiling so the loop seam has no filter edge transient."""
    import numpy as np
    n = len(y)
    return _polish(np.vstack([y, y, y]))[n:2 * n]


E.polish = polish_loop


def balance(cue, targets, iters=2):
    """Set each channel's CC7 volume so its isolated RMS (dB) lands on targets[label]."""
    import numpy as np
    for _ in range(iters):
        got = E.stems(cue)
        new = []
        want = {}
        for ch, prog, vol, pan, rev in cue.setup:
            lab = cue.label[ch]
            want[ch] = vol * 10 ** ((targets[lab] - got[lab]) / 40)
        top = max(want.values())
        k = min(1.0, 124 / top) if top > 0 else 1.0
        for ch, prog, vol, pan, rev in cue.setup:
            new.append((ch, prog, int(np.clip(round(want[ch] * k), 8, 127)), pan, rev))
        cue.setup[:] = new
    print(cue.name, "vols", {cue.label[a[0]]: a[2] for a in cue.setup})


def sb(text, bars=None):
    """Split a token string into one string per 4-beat bar (asserts clean bar lines)."""
    out, cur, t = [], [], 0.0
    for tok in text.split():
        d = float(tok.rstrip("!").split(":")[1])
        cur.append(tok)
        t += d
        if abs(t - 4) < 1e-6:
            out.append(" ".join(cur)); cur, t = [], 0.0
        elif t > 4 + 1e-6:
            raise ValueError("token crosses barline: " + tok)
    if cur:
        cur.append("r:%g" % (4 - t)); out.append(" ".join(cur))
    return out


TA, MIN, COL, LEV, CNT = sb(THEME_A), sb(MINUTE), sb(COLLECTOR), sb(LEVIATHAN), sb(COUNTER_A)
BASSA, BR = sb(BASS_A), sb(BRIDGE)
assert len(TA) == 8 and len(BASSA) == 8 and len(CNT) == 8 and len(MIN) == 4 and len(COL) == 4 and len(LEV) == 4


def stealth_museum():
    c = E.OCue("ost_stealth_museum", 108, 8, title="Museum After Hours (stealth)", use="stealth loop, Collector museum",
               key="D minor", seed=21)
    c.prog(0, THEME_A_CHORDS)
    bass = c.inst(0, E.ABASS, 105, 60, 20, layer="base", label="acoustic bass")
    c.kit(E.KIT_BRUSH, vol=90, reverb=25, layer="base")
    mar = c.inst(1, E.MARIMBA, 100, 40, 40, layer="near", mel=True, label="marimba")
    cla = c.inst(2, E.CLARINET, 85, 84, 45, layer="near", mel=True, label="clarinet")
    piz = c.inst(3, E.PIZZ, 105, 70, 40, layer="suspicion", mel=True, label="pizzicato theme")
    trm = c.inst(4, E.TREMOLO, 80, 64, 55, layer="suspicion", label="tremolo strings")
    tim = c.inst(5, E.TIMPANI, 100, 64, 45, layer="spotted", label="timpani")
    hrp = c.inst(6, E.HARPSI, 100, 90, 35, layer="spotted", mel=True, label="harpsichord")
    c.tune(bass, 0, BASSA, 84, 0.8)
    c.rep(DRUM, 0, 8, "42:.5! 42:.5 42:.5 42:.5 42:.5! 42:.5 42:.5 42:.5", 50)
    c.rep(DRUM, 0, 8, "r:1 38:1 r:1 38:1", 34)
    c.tune(mar, 0, CNT, 88, 0.7)
    c.tune(cla, 0, CNT, 62, 0.9, tr=12)
    c.tune(piz, 0, TA, 92, 0.6)
    c.pat(trm, 0, 8, "X:4", 52, 1.0, lo=53, voices=3)
    c.pat(tim, 0, 8, "R:1! r:1.5 R:.5! r:1", 88, 0.7, lo=38)
    c.tune(hrp, 0, COL, 78, 0.7)
    c.tune(hrp, 4, COL, 78, 0.7)
    return c


def stealth_clock():
    c = E.OCue("ost_stealth_clock", 99, 8, title="Tick Tock Lair (stealth)", use="stealth loop, Madame Minute's clock lair",
               key="D minor", seed=22)
    c.prog(0, THEME_A_CHORDS)
    bass = c.inst(0, E.ABASS, 100, 60, 20, layer="base", label="acoustic bass")
    c.kit(E.KIT_STD, vol=85, reverb=20, layer="base")
    box = c.inst(1, E.MUSICBOX, 105, 40, 55, layer="near", mel=True, label="music box")
    cel = c.inst(2, E.CELESTA, 75, 88, 60, layer="near", mel=True, label="celesta")
    piz = c.inst(3, E.PIZZ, 105, 70, 40, layer="suspicion", mel=True, label="pizzicato theme")
    trm = c.inst(4, E.TREMOLO, 80, 64, 55, layer="suspicion", label="tremolo strings")
    tim = c.inst(5, E.TIMPANI, 100, 64, 45, layer="spotted", label="timpani")
    xyl = c.inst(6, E.XYLO, 105, 80, 35, layer="spotted", mel=True, label="xylophone")
    c.tune(bass, 0, BASSA, 80, 0.7)
    c.rep(DRUM, 0, 8, "76:1! 77:1 76:1 77:1", 70)                       # tick, tock
    c.rep(DRUM, 0, 8, "r:.5 75:.5 r:.5 75:.5 r:.5 75:.5 r:.5 75:.5", 34)  # clock-work claves
    for b in (0, 4):
        c.tune(box, b, MIN, 82, 0.55)
        c.tune(cel, b, MIN, 55, 0.5, tr=12)
    c.tune(piz, 0, TA, 92, 0.6)
    c.pat(trm, 0, 8, "X:4", 50, 1.0, lo=53, voices=3)
    c.pat(tim, 0, 8, "R:1! r:1.5 R:.5! r:1", 86, 0.7, lo=38)
    for b in (0, 4):
        c.tune(xyl, b, MIN, 78, 0.5)
    return c


def stealth_kaiju():
    c = E.OCue("ost_stealth_kaiju", 60, 8, title="Something Big Is Breathing (stealth)", use="stealth loop, Leviathan",
               key="D minor", seed=23)
    c.prog(0, LEVIATHAN_CHORDS * 2)
    tub = c.inst(0, E.TUBA, 100, 56, 40, layer="base", mel=True, label="tuba")
    con = c.inst(1, E.CONTRA, 100, 72, 40, layer="base", mel=True, label="contrabass")
    dro = c.inst(2, E.CELLO, 70, 64, 60, layer="base", label="drone cello")
    cel = c.inst(3, E.CELESTA, 100, 88, 75, layer="near", mel=True, label="celesta")
    cho = c.inst(4, E.CHOIR, 80, 64, 70, layer="suspicion", label="choir pad")
    tim = c.inst(5, E.TIMPANI, 105, 64, 55, layer="spotted", label="timpani")
    hit = c.inst(6, ORCHHIT, 90, 64, 45, layer="spotted", label="orchestra hit")
    for b in (0, 4):
        c.tune(tub, b, LEV, 84, 0.95)
        c.tune(con, b, LEV, 78, 0.95)
    c.seq(dro, 0, "D2+A2:16", 55, 0.99); c.seq(dro, 16, "D2+A2:16", 55, 0.99)
    c.swell(dro, 0, 16, 55, 110); c.swell(dro, 16, 32, 110, 55)
    c.tune(cel, 0, [TA[0], "", "r:2 D4:.5 F4:.5 A4:1", "", TA[0], "", "D4:.5 F4:.5 Ab4:1! r:2", ""], 66, 0.7)
    c.pat(cho, 0, 8, "X:4", 50, 1.0, lo=50, voices=3)
    c.swell(cho, 0, 32, 70, 120)
    c.pat(tim, 0, 8, "R:2! r:2", 90, 0.9, lo=38)
    c.pat(hit, 0, 8, "X:.5! r:3.5", 85, 0.6, lo=50, skip=(1, 3, 5, 7))
    return c


def chase():
    c = E.OCue("ost_chase", 156, 16, title="Caught Red-Handed (chase)", use="chase loop", key="D minor", seed=24)
    # chord/bass source per 4-bar block: theme 1-4, tension (chords 5-8), theme 5-8, tension (chords 1-4 + slink)
    src = [0, 4, 4, 0]
    c.prog(0, sum([THEME_A_CHORDS[s:s + 4] for s in src], []))
    bs = c.inst(0, 33 + 1, 105, 60, 15, layer="main", label="pick bass")
    ab = c.inst(1, E.ABASS, 85, 68, 15, layer="main", label="acoustic bass")
    br = c.inst(2, E.BRASS, 110, 64, 35, layer="main", mel=True, label="brass section")
    xy = c.inst(3, E.XYLO, 90, 84, 30, layer="main", mel=True, label="xylophone")
    st = c.inst(4, E.STRINGS, 85, 50, 40, layer="main", label="string stabs")
    c.kit(E.KIT_POWER, vol=100, reverb=25)
    for blk, s in enumerate(src):
        b0 = blk * 4
        c.tune(ab, b0, BASSA[s:s + 4], 84, 0.6)
        c.pat(bs, b0, 4, "R:.5! R:.5 R:.5 R:.5 5:.5! R:.5 R:.5 8:.5", 80, 0.6, lo=36)
        if blk in (0, 2):
            c.tune(br, b0, TA[s:s + 4], 98, 0.62)
            c.tune(xy, b0, TA[s:s + 4], 70, 0.45, tr=12)
            c.pat(st, b0, 4, "X:.5! r:1 X:.5 r:.5 X:.5! r:1", 70, 0.5, lo=55, voices=3)
        else:
            c.pat(br, b0, 4, "X:.5! r:.5 X:.5 r:.5 X:.5! r:.5 X:.5 r:.5", 92, 0.45, lo=50, voices=3, skip=((3,) if blk == 3 else ()))
            c.pat(st, b0, 4, "R:.5 5:.5 R:.5 5:.5 R:.5 5:.5 R:.5 5:.5", 62, 0.5, lo=62)
            c.pat(xy, b0, 4, "r:.5 8:.5 r:.5 8:.5 r:.5 8:.5 r:.5 8:.5", 66, 0.4, lo=74)
    c.tune(br, 15, [BR[7]], 100, 0.7, tr=0)           # bridge slink turnaround
    c.tune(xy, 15, [BR[7]], 74, 0.5, tr=12)
    # drums
    c.rep(DRUM, 0, 16, "36:1! 42:.5 42:.5 38:1! 42:.5 42:.5", 92)
    c.rep(DRUM, 0, 16, "51:.5 51:.5 51:.5 51:.5 51:.5 51:.5 51:.5 51:.5", 54)
    c.rep(DRUM, 0, 16, "r:1.5 36:.5 r:1.5 36:.5", 74)
    for b in (3, 7, 11):
        c.seq(DRUM, b * 4 + 3, "38:.25 38:.25 38:.25 38:.25", 90)
    c.seq(DRUM, 0, "49:1!", 100); c.seq(DRUM, 16 * 4 - 4 + 0, "49:.5", 0)
    for b in (4, 8, 12):
        c.seq(DRUM, b * 4, "49:1!", 96)
    return c


def collapse():
    c = E.OCue("ost_collapse", 168, 8, title="Everything Is Falling (collapse)", use="collapse/escape-countdown loop",
               key="D major, rising", seed=25)
    roots = ["D", "Eb", "E", "F"]
    c.prog(0, sum([[r, r] for r in roots], []))
    br = c.inst(0, E.BRASS, 110, 64, 35, layer="main", mel=True, label="brass section")
    tp = c.inst(1, E.TRUMPET, 85, 80, 35, layer="main", mel=True, label="trumpet")
    xy = c.inst(2, E.XYLO, 100, 84, 30, layer="main", label="xylophone countdown")
    tr = c.inst(3, E.TREMOLO, 90, 56, 45, layer="main", label="tremolo strings")
    ti = c.inst(4, E.TIMPANI, 110, 64, 45, layer="main", label="timpani")
    ht = c.inst(5, ORCHHIT, 90, 64, 40, layer="main", label="orchestra hit")
    bs = c.inst(6, E.EBASS, 100, 62, 15, layer="main", label="bass")
    c.kit(E.KIT_POWER, vol=95, reverb=25)
    TB = sb(THEME_B)[:2]
    for k in range(4):
        b0 = 2 * k
        c.tune(br, b0, TB, 98, 0.65, tr=k)
        c.tune(tp, b0, TB, 70, 0.6, tr=k)
        c.pat(xy, b0, 2, "R:.5! 3:.5 5:.5 3:.5 8:.5! 5:.5 3:.5 5:.5", 74, 0.5, lo=74)
        c.pat(tr, b0, 2, "X:4", 66, 1.0, lo=55, voices=3)
        c.pat(bs, b0, 2, "R:.5! R:.5 R:.5 R:.5 R:.5! R:.5 5:.5 R:.5", 84, 0.6, lo=36)
        c.pat(ti, b0, 2, "R:1! r:1 R:.5 R:.5 R:1!", 90, 0.7, lo=38)
        c.pat(ht, b0, 2, "X:.5! r:3.5", 76, 0.5, lo=50, skip=(1,))
    # timpani rolls into each repeat
    for k in range(4):
        end = (2 * k + 2) * 4
        c.seq(ti, end - 1, " ".join(["%s:.25" % "A2"] * 4), 72 + 8 * k, 0.9)
    c.rep(DRUM, 0, 8, "36:1! 42:.5 42:.5 38:1! 42:.5 38:.5", 90)
    c.rep(DRUM, 0, 8, "r:1.5 36:.5 r:1.5 36:.5", 70)
    c.rep(DRUM, 0, 8, "51:.5 51:.5 51:.5 51:.5 51:.5 51:.5 51:.5 51:.5", 50)
    for b in (0, 2, 4, 6):
        c.seq(DRUM, b * 4, "49:1!", 92)
    return c


def kaiju_escape():
    c = E.OCue("ost_kaiju_escape", 150, 8, title="Run From The Leviathan (kaiju escape)", use="kaiju chase loop",
               key="D minor", seed=26)
    c.prog(0, LEVIATHAN_CHORDS * 2)
    tub = c.inst(0, E.TUBA, 105, 58, 30, layer="main", mel=True, label="tuba")
    con = c.inst(1, E.CONTRA, 100, 70, 30, layer="main", mel=True, label="contrabass")
    br = c.inst(2, E.BRASS, 105, 64, 35, layer="main", mel=True, label="brass fragments")
    ti = c.inst(3, E.TIMPANI, 110, 64, 45, layer="main", label="timpani")
    tr = c.inst(4, E.TREMOLO, 80, 56, 45, layer="main", label="tremolo strings")
    c.kit(E.KIT_ORCH, vol=90, reverb=25)
    for b in (0, 4):
        c.tune(tub, b, LEV, 98, 0.9)
        c.tune(con, b, LEV, 88, 0.9)
    c.pat(ti, 0, 8, "R:.5! R:.5 r:.5 R:.5 R:.5! r:.5 R:.5 R:.5", 82, 0.6, lo=38)
    c.pat(tr, 0, 8, "X:4", 58, 1.0, lo=53, voices=3)
    for b in (0, 4):
        c.tune(br, b, [TA[0], "", "r:2 D4:.5 E4:.5 F4:1", "F4:2! r:2"], 96, 0.65)
    c.rep(DRUM, 0, 8, "36:1! r:1 36:1! r:1", 90)
    c.rep(DRUM, 0, 8, "r:1 41:.5 41:.5 r:1 41:1", 70)
    c.rep(DRUM, 0, 8, "r:.5 42:.5 r:.5 42:.5 r:.5 42:.5 r:.5 42:.5", 50)
    return c


TARGETS = {
    "ost_stealth_museum": {"acoustic bass": -34, "drums": -42, "marimba": -30, "clarinet": -35, "pizzicato theme": -30,
                           "tremolo strings": -37, "timpani": -36, "harpsichord": -30},
    "ost_stealth_clock": {"acoustic bass": -34, "drums": -40, "music box": -30, "celesta": -37, "pizzicato theme": -30,
                          "tremolo strings": -37, "timpani": -36, "xylophone": -31},
    "ost_stealth_kaiju": {"tuba": -30, "contrabass": -35, "drone cello": -42, "celesta": -34, "choir pad": -40,
                          "timpani": -38, "orchestra hit": -38},
    "ost_chase": {"pick bass": -38, "acoustic bass": -41, "brass section": -29, "xylophone": -38, "string stabs": -43,
                  "drums": -36},
    "ost_collapse": {"brass section": -29, "trumpet": -35, "xylophone countdown": -38, "tremolo strings": -42,
                     "timpani": -40, "orchestra hit": -42, "bass": -40, "drums": -38},
    "ost_kaiju_escape": {"tuba": -29, "contrabass": -33, "brass fragments": -31, "timpani": -39,
                         "tremolo strings": -43, "drums": -39},
}

CUES = [stealth_museum, stealth_clock, stealth_kaiju, chase, collapse, kaiju_escape]

if __name__ == "__main__":
    want = sys.argv[1:]
    rep = E.load_report()
    for f in CUES:
        cue = f()
        if want and cue.name not in want and f.__name__ not in want:
            continue
        balance(cue, TARGETS[cue.name])
        E.build(cue, rep, with_stems=True)
        E.save_report(rep)
