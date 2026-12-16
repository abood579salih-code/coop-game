#!/usr/bin/env python3
"""CAPERS OST, set A: title, HQ, briefing, victory, busted, credits and the four stingers.
Run from the repo root:  python3 tools/audio/ost/cues_a.py   (renders everything)
or name cues:            python3 tools/audio/ost/cues_a.py ost_title ost_busted
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import engine as E
from theme import *
E.REPORT = os.path.join(HERE, "report_a.json")
D = E.DRUMS


def fx(chords):
    """engine's Chord has no 'sus4'; its 'sus' is the same 7sus4 shape."""
    return [c.replace("sus4", "sus") for c in chords]


def bars_of(text, a=0, b=None):
    """Slice a phrase string into bars a..b-1 (4 beats each), returned as one string."""
    out, cur, t = [], [], 0.0
    for tok in text.split():
        dur = float(tok.rstrip("!").split(":")[1])
        cur.append(tok)
        t += dur
        if abs(t - 4.0) < 1e-6:
            out.append(" ".join(cur)); cur, t = [], 0.0
        elif t > 4.0:
            raise ValueError("phrase crosses a bar line: " + tok)
    assert not cur, "phrase does not fill whole bars"
    return " ".join(out[a:b])


def mel(cue, ch, bar0, text, vel=85, gate=0.92, tr=0):
    cue.seq(ch, bar0 * cue.bar, text, vel, gate, tr)


def drums(cue, bar0, n, text, vel=60, skip=()):
    cue.rep(D, bar0, n, text, vel, 0.5, skip)


SNAPS = "r:1 39:1 r:1 39:1"
BRUSH = "42:1 42:.5 42:.5 42:1 42:.5 42:.5"
BRUSH_SW = "36:1 38:1 36:1 38:1"
COMBO = "36:1 38:1 36:.5 36:.5 38:1"
HATS = "42:.5 42:.5 42:.5 42:.5 42:.5 42:.5 42:.5 42:.5"
WALK = "R:1 5:1 3:1 A:1"


def pad(cue, ch, bar0, n, vel=55, lo=53):
    cue.pat(ch, bar0, n, "X:4", vel, 0.98, lo, voices=3)


def stab(cue, ch, bar0, n, vel=62, lo=55):
    cue.pat(ch, bar0, n, "r:1.5 X:.5 r:1.5 X:.5", vel, 0.6, lo, voices=3)


def finish(cue, rep):
    E.build(cue, rep)


# ---------------------------------------------------------------- 1 title
def title(rep):
    c = E.OCue("ost_title", 108, 48, title="Capers Main Title", use="title screen", key="Dm", lufs=-16.0, seed=11)
    vib = c.inst(0, E.VIBES, 127, 56, 45, mel=True)
    bass = c.inst(1, E.ABASS, 52, 64, 20)
    clar = c.inst(2, E.CLARINET, 127, 78, 40, mel=True)
    mut = c.inst(3, E.MUTED_TPT, 92, 50, 40, mel=True)
    strs = c.inst(4, E.SLOW_STR, 101, 64, 55)
    tpt = c.inst(5, E.TRUMPET, 90, 46, 40, mel=True)
    sax = c.inst(6, E.SAX_TEN, 88, 82, 40, mel=True)
    pno = c.inst(7, E.EPIANO, 111, 36, 35)
    c.kit(E.KIT_BRUSH, 85, 25)
    c.prog(0, THEME_A_CHORDS)
    c.prog(8, THEME_A_CHORDS)
    c.prog(16, BRIDGE_CHORDS)
    c.prog(24, THEME_A_CHORDS)
    c.prog(32, fx(THEME_B_CHORDS))
    c.prog(40, TAG_CHORDS)
    c.prog(44, ["Dm6", "Dm6", "Gm6", "A7"])
    # A, snaps and brushes, vibes + acoustic bass
    mel(c, vib, 0, THEME_A, 82)
    mel(c, bass, 0, BASS_A, 78, 0.85)
    drums(c, 0, 8, SNAPS, 55); drums(c, 0, 8, BRUSH, 38)
    # A again, clarinet counter-melody enters, piano stabs
    mel(c, vib, 8, THEME_A, 84)
    mel(c, clar, 8, COUNTER_A, 74, 0.95)
    mel(c, bass, 8, BASS_A, 80, 0.85)
    stab(c, pno, 8, 8)
    drums(c, 8, 8, BRUSH_SW, 42); drums(c, 8, 8, BRUSH, 38)
    # bridge: muted trumpet + strings, walking bass
    mel(c, mut, 16, BRIDGE, 86, 0.95)
    pad(c, strs, 16, 8, 55)
    c.pat(bass, 16, 8, WALK, 74, 0.9, 33)
    drums(c, 16, 8, BRUSH_SW, 44); drums(c, 16, 8, BRUSH, 36)
    # A third time: vibes + muted trumpet answer, strings under
    mel(c, vib, 24, THEME_A, 80)
    mel(c, mut, 24, THEME_A, 70, 0.9, 12)
    mel(c, clar, 24, COUNTER_A, 66, 0.95)
    mel(c, bass, 24, BASS_A, 80, 0.85)
    pad(c, strs, 24, 8, 48)
    drums(c, 24, 8, COMBO, 50); drums(c, 24, 8, HATS, 36)
    # B: brass + tenor sax, full band, same 108 bpm
    mel(c, tpt, 32, THEME_B, 90, 0.9)
    mel(c, sax, 32, THEME_B, 80, 0.92, -12)
    mel(c, bass, 32, BASS_B, 84, 0.9)
    stab(c, pno, 32, 8, 70)
    pad(c, strs, 32, 8, 55)
    drums(c, 32, 8, COMBO, 62); drums(c, 32, 8, HATS, 42)
    c.note(D, E.CRASH, 32 * 4, 4, 70, 1.0)
    # tag (muted trumpet) and a vamp that falls back into A
    mel(c, mut, 40, TAG, 84, 0.9)
    c.pat(bass, 40, 4, WALK, 76, 0.9, 33)
    drums(c, 40, 4, BRUSH_SW, 44)
    c.pat(bass, 44, 4, "R:1.5 5:.5 R:1 5:1", 72, 0.8, 33)
    c.pat(pno, 44, 4, "r:1 X:.5 r:1.5 X:.5 r:.5", 52, 0.6, 55, voices=3)
    drums(c, 44, 4, SNAPS, 55); drums(c, 44, 4, BRUSH, 36)
    finish(c, rep)


# ---------------------------------------------------------------- 2 HQ
def hq(rep):
    c = E.OCue("ost_hq", 96, 16, title="The Daily Caper", use="hideout / HQ hub", key="Dm", swing=True, lufs=-16.0, seed=21)
    ep = c.inst(0, E.EPIANO, 116, 44, 30)
    bass = c.inst(1, E.ABASS, 52, 64, 15)
    wb = c.inst(2, E.WOODBLOCK_P, 127, 90, 20)
    bell = c.inst(3, 112, 127, 72, 55)
    mut = c.inst(4, E.MUTED_TPT, 92, 52, 40, mel=True)
    c.kit(E.KIT_BRUSH, 85, 20)
    c.prog(0, THEME_A_CHORDS); c.prog(8, THEME_A_CHORDS[4:] + THEME_A_CHORDS[:4])
    c.pat(bass, 0, 16, "R:1 5:1 3:1 A:1", 72, 0.9, 33)
    c.pat(ep, 0, 16, "r:1.5 X:.5 r:1 X:.5 r:.5", 62, 0.7, 53, voices=3)
    c.rep(wb, 0, 16, "G5:.5 G5:.5 G5:.5 G5:.5 G5:.5 G5:.5 G5:.5 G5:.5", 38, 0.4)
    for i in range(3, 16, 4):
        c.seq(bell, i * 4 + 3, "C7:1", 72)
    drums(c, 0, 16, "42:1 42:.5 42:.5 42:1 42:.5 42:.5", 40)
    drums(c, 0, 16, "36:1 38:1 36:1 38:1", 38)
    drums(c, 0, 16, "r:1 44:1 r:1 44:1", 52)
    # phrases: 1 plays, 2 rests, 3 plays, 4 rests
    mel(c, mut, 0, bars_of(THEME_A, 0, 4), 74)
    mel(c, mut, 8, bars_of(THEME_A, 4, 8), 74)
    finish(c, rep)


# ---------------------------------------------------------------- 3 briefing
def briefing(rep):
    c = E.OCue("ost_briefing", 100, 8, title="Briefing Room", use="mission briefing", key="Dm", lufs=-16.0, seed=31)
    bass = c.inst(0, E.ABASS, 52, 64, 15)
    pz = c.inst(1, E.PIZZ, 127, 60, 40, mel=True)
    c.kit(E.KIT_BRUSH, 80, 20)
    c.prog(0, ["Dm6"] * 4 + ["Dm6", "Dm6", "Gm6", "A7"])
    c.pat(bass, 0, 4, "R:1.5 5:.5 R:1 3:.5 5:.5", 78, 0.85, 33)
    c.pat(bass, 4, 3, "R:1.5 5:.5 R:1 3:.5 5:.5", 70, 0.85, 33)
    c.seq(bass, 7 * 4, "A2:1.5 E2:.5 A2:2", 70, 0.85)
    drums(c, 0, 8, SNAPS, 58); drums(c, 0, 8, "42:1 42:1 42:1 42:1", 30)
    mel(c, pz, 4, bars_of(THEME_A, 0, 4), 90, 0.5)
    finish(c, rep)


# ---------------------------------------------------------------- 4 victory
def victory(rep):
    c = E.OCue("ost_victory", 126, 13, title="Case Closed", use="mission victory", key="D", loop=False,
               tail=2.2, lufs=-14.0, seed=41)
    tp = c.inst(0, E.TRUMPET, 100, 48, 40, mel=True)
    hn = c.inst(1, E.HORN, 90, 78, 45)
    sax = c.inst(2, E.SAX_TEN, 85, 84, 35)
    bass = c.inst(3, E.ABASS, 52, 64, 15)
    tb = c.inst(4, E.TUBBELL, 80, 60, 70)
    tbn = c.inst(5, E.TROMBONE, 90, 40, 40, mel=True)
    pno = c.inst(6, E.PIANO, 80, 40, 30)
    c.kit(E.KIT_STD, 95, 30)
    c.prog(0, HERO_CHORDS)
    c.prog(4, fx(THEME_B_CHORDS)[4:8])
    c.prog(8, TAG_CHORDS)
    c.prog(12, ["D"])
    mel(c, tp, 0, HERO, 96, 0.9); mel(c, hn, 0, HERO, 80, 0.9, -12)
    hb = bars_of(THEME_B, 4, 8)
    mel(c, tp, 4, hb, 96, 0.9); mel(c, sax, 4, hb, 84, 0.92, -12); mel(c, hn, 4, hb, 78, 0.9, -12)
    mel(c, tbn, 4, hb, 80, 0.9, -24)
    for ch, tr in ((tp, 0), (tbn, -12), (hn, -12)):
        mel(c, ch, 8, TAG, 100, 0.85, tr)
    # final chord, D6 on top
    for k in ("D3", "A3", "D4", "F#4", "A4", "D5"):
        c.note(tp if k[-1] == "5" else hn, E.pitch(k), 12 * 4, 4, 100, 0.99)
    c.note(tp, E.pitch("D6"), 12 * 4, 4, 100, 0.99)
    c.note(bass, E.pitch("D2"), 12 * 4, 2, 90, 0.95)
    c.note(tb, E.pitch("D5"), 12 * 4, 4, 85, 0.99); c.note(tb, E.pitch("A5"), 12 * 4, 4, 70, 0.99)
    # tubular bells ring over the whole cue
    mel(c, tb, 4, "r:.5 D5:.5 A5:1.5! r:.5 F#5:.5 A5:1 r:2 D5:1 r:2 A5:1", 70, 0.99)
    c.pat(bass, 0, 4, "R:1 5:1 R:1 5:1", 82, 0.85, 33)
    c.pat(bass, 4, 4, "R:1 5:1 3:1 5:1", 82, 0.85, 33)
    c.pat(bass, 8, 4, WALK, 80, 0.85, 33)
    c.pat(pno, 0, 8, "X:1 X:1 X:1 X:1", 70, 0.7, 53, voices=3)
    drums(c, 0, 12, "36:1 38:1 36:1 38:1", 82)
    drums(c, 0, 12, HATS, 52)
    c.note(D, E.CRASH, 0, 4, 90, 1.0); c.note(D, E.CRASH, 4 * 4, 4, 90, 1.0); c.note(D, E.CRASH, 12 * 4, 4, 100, 1.0)
    c.note(D, 38, 11 * 4 + 3, .5, 90); c.note(D, 38, 11 * 4 + 3.5, .5, 100)
    finish(c, rep)


# ---------------------------------------------------------------- 5 busted
def busted(rep):
    c = E.OCue("ost_busted", 80, 2, title="Busted", use="caught / fail", key="Dm", loop=False, tail=0.5,
               lufs=-14.0, seed=51)
    tbn = c.inst(0, E.TROMBONE, 100, 56, 40, mel=True)
    mut = c.inst(1, E.MUTED_TPT, 90, 72, 40, mel=True)
    tuba = c.inst(2, E.TUBA, 105, 60, 30)
    tim = c.inst(3, E.TIMPANI, 110, 64, 45)
    c.prog(0, ["Dm6", "Dm6"])
    mel(c, tbn, 0, bars_of(THEME_A, 0, 2), 92, 0.98)
    mel(c, mut, 0, bars_of(THEME_A, 0, 2), 70, 0.98, 12)
    # the trombone sags on its last note
    c.bend(tbn, 6.0, 0.0); c.bend(tbn, 7.0, -0.7); c.bend(tbn, 8.0, -1.0); c.bend(tbn, 8.6, 0.0)
    c.seq(tuba, 5.0, "F2:1 E2:1 D2:2", 105, 0.9)
    c.note(tim, E.pitch("D2"), 7.0, 1.0, 120, 1.0)
    finish(c, rep)


# ---------------------------------------------------------------- 6 credits
def credits(rep):
    c = E.OCue("ost_credits", 112, 40, title="Capers Credits Medley", use="credits", key="D", lufs=-16.0, seed=61)
    vib = c.inst(0, E.VIBES, 127, 56, 45, mel=True)
    bass = c.inst(1, E.ABASS, 52, 64, 18)
    hps = c.inst(2, E.HARPSI, 127, 50, 35, mel=True)
    bsn = c.inst(3, E.BASSOON, 120, 78, 35, mel=True)
    mbx = c.inst(4, E.MUSICBOX, 127, 46, 50, mel=True)
    cel = c.inst(5, E.CELESTA, 114, 84, 50)
    wb = c.inst(6, E.WOODBLOCK_P, 127, 64, 20)
    tuba = c.inst(7, E.TUBA, 100, 54, 35, mel=True)
    cb = c.inst(8, E.CONTRA, 75, 70, 30)
    cho = c.inst(10, E.CHOIR, 88, 64, 60)
    strs = c.inst(11, E.SLOW_STR, 101, 64, 55)
    hn = c.inst(12, E.HORN, 88, 80, 40, mel=True)
    tp = c.inst(13, E.TRUMPET, 90, 46, 40, mel=True)
    sax = c.inst(14, E.SAX_TEN, 84, 84, 35)
    pno = c.inst(15, E.EPIANO, 108, 38, 30)
    c.kit(E.KIT_BRUSH, 85, 25)
    c.prog(0, THEME_A_CHORDS); c.prog(8, COLLECTOR_CHORDS); c.prog(12, MINUTE_CHORDS)
    c.prog(16, LEVIATHAN_CHORDS); c.prog(20, BRIDGE_CHORDS); c.prog(28, fx(THEME_B_CHORDS))
    c.prog(36, TAG_CHORDS)
    # 0-7 Theme A on vibes
    mel(c, vib, 0, THEME_A, 84); mel(c, bass, 0, BASS_A, 78, 0.85)
    drums(c, 0, 8, SNAPS, 55); drums(c, 0, 8, BRUSH, 38)
    # 8-11 Collector: harpsichord + bassoon
    mel(c, hps, 8, COLLECTOR, 88, 0.8); mel(c, bsn, 8, COLLECTOR, 70, 0.9, -24)
    c.pat(bass, 8, 4, "R:1 5:1 R:1 5:1", 70, 0.8, 33)
    drums(c, 8, 4, "42:1 42:1 42:1 42:1", 34)
    # 12-15 Minute: music box + celesta + woodblock
    mel(c, mbx, 12, MINUTE, 84, 0.7); mel(c, cel, 12, MINUTE, 60, 0.7, 12)
    c.rep(wb, 12, 4, "G5:.5 r:.5 G5:.5 r:.5 G5:.5 r:.5 G5:.5 r:.5", 60, 0.4)
    c.pat(bass, 12, 4, "R:.5 r:.5 R:.5 r:.5 5:.5 r:.5 5:.5 r:.5", 66, 0.5, 33)
    # 16-19 Leviathan: tuba + contrabass + choir pad
    mel(c, tuba, 16, LEVIATHAN, 100, 0.95)
    mel(c, cb, 16, LEVIATHAN, 90, 0.95)
    pad(c, cho, 16, 4, 52, 48)
    c.note(D, 47, 16 * 4, 2, 90, 1.0)
    # 20-27 Bridge: strings + horn
    mel(c, hn, 20, BRIDGE, 86, 0.95, -12)
    mel(c, strs, 20, BRIDGE, 60, 0.98)
    c.pat(bass, 20, 8, WALK, 74, 0.9, 33)
    drums(c, 20, 8, BRUSH_SW, 44); drums(c, 20, 8, BRUSH, 36)
    # 28-35 Theme B, full band
    mel(c, tp, 28, THEME_B, 90, 0.9); mel(c, sax, 28, THEME_B, 80, 0.92, -12)
    mel(c, vib, 28, THEME_B, 60, 0.8, 12)
    mel(c, bass, 28, BASS_B, 84, 0.9)
    stab(c, pno, 28, 8, 70); pad(c, strs, 28, 8, 52)
    drums(c, 28, 8, COMBO, 62); drums(c, 28, 8, HATS, 42)
    c.note(D, E.CRASH, 28 * 4, 4, 70, 1.0)
    # 36-39 Tag
    mel(c, tp, 36, TAG, 86, 0.9); mel(c, hn, 36, TAG, 70, 0.9, -12)
    c.pat(bass, 36, 4, WALK, 76, 0.9, 33)
    drums(c, 36, 4, BRUSH_SW, 44)
    finish(c, rep)


# ---------------------------------------------------------------- 7 stingers
def st_hero(rep):
    c = E.OCue("ost_stinger_hero", 136, 3, title="Hero Sting", use="hero reveal", key="D", loop=False, tail=0.9,
               lufs=-14.0, seed=71)
    tp = c.inst(0, E.TRUMPET, 100, 48, 40, mel=True)
    hn = c.inst(1, E.HORN, 90, 78, 40)
    tb = c.inst(2, E.TROMBONE, 90, 54, 40)
    tim = c.inst(3, E.TIMPANI, 100, 64, 45)
    c.prog(0, ["D", "D", "D"])
    mel(c, tp, 0, bars_of(HERO, 0, 2), 98, 0.92)
    mel(c, hn, 0, bars_of(HERO, 0, 2), 82, 0.92, -12)
    for ch, notes in ((tp, "A4+D5+F#5"), (hn, "D3+A3"), (tb, "D3+D4")):
        c.seq(ch, 8, notes + ":4", 100, 0.98)
    c.note(tim, E.pitch("D2"), 8, 2, 105, 1.0)
    finish(c, rep)


def st_collector(rep):
    c = E.OCue("ost_stinger_collector", 96, 2, title="Collector Sting", use="collector reveal", key="Dm",
               loop=False, tail=1.0, lufs=-14.0, seed=72)
    hp = c.inst(0, E.HARPSI, 127, 48, 30, mel=True)
    bs = c.inst(1, E.BASSOON, 127, 80, 35)
    c.prog(0, ["Dm", "A7"])
    mel(c, hp, 0, bars_of(COLLECTOR, 0, 2), 92, 0.8)
    mel(c, bs, 0, bars_of(COLLECTOR, 0, 2), 70, 0.85, -24)
    c.seq(hp, 6, "A3+C#4+E4+G4:2", 96, 0.9)
    finish(c, rep)


def st_minute(rep):
    c = E.OCue("ost_stinger_minute", 132, 2, title="Minute Sting", use="timer villain", key="Dm", loop=False,
               tail=1.2, lufs=-14.0, seed=73)
    mb = c.inst(0, E.MUSICBOX, 127, 46, 50, mel=True)
    wb = c.inst(1, E.WOODBLOCK_P, 127, 80, 20)
    cl = c.inst(2, E.CELESTA, 101, 84, 50)
    c.prog(0, ["Dm6", "Dm6"])
    t = "D5:0.5! C#5:0.5 C5:0.5 B4:0.5 C5:0.5"
    mel(c, mb, 0, " ".join([t] * 3) + " D5:.5! r:.5", 92, 0.7)
    mel(c, cl, 0, " ".join([t] * 3) + " D5:.5! r:.5", 60, 0.7, 12)
    c.rep(wb, 0, 2, "G5:.5 G5:.5 G5:.5 G5:.5 G5:.5 G5:.5 G5:.5 G5:.5", 70, 0.4)
    finish(c, rep)


def st_leviathan(rep):
    c = E.OCue("ost_stinger_leviathan", 54, 1.25, title="Leviathan Sting", use="boss reveal", key="Dm", loop=False,
               tail=1.2, lufs=-14.0, seed=74)
    tu = c.inst(0, E.TUBA, 105, 56, 30, mel=True)
    cb = c.inst(1, E.CONTRA, 75, 72, 30)
    tim = c.inst(2, E.TIMPANI, 100, 64, 45)
    c.prog(0, ["Dm", "Ab7"])
    for ch in (tu, cb):
        c.seq(ch, 0, "D2:2.5 Ab2:2.5", 105, 0.97)
    c.note(tim, E.pitch("D2"), 0, 1, 100, 1.0); c.note(tim, E.pitch("Ab1"), 2.5, 1, 105, 1.0)
    finish(c, rep)


CUES = {"ost_title": title, "ost_hq": hq, "ost_briefing": briefing, "ost_victory": victory,
        "ost_busted": busted, "ost_credits": credits, "ost_stinger_hero": st_hero,
        "ost_stinger_collector": st_collector, "ost_stinger_minute": st_minute,
        "ost_stinger_leviathan": st_leviathan}

if __name__ == "__main__":
    names = sys.argv[1:] or list(CUES)
    rep = E.load_report()
    for n in names:
        CUES[n](rep)
        E.save_report(rep)
