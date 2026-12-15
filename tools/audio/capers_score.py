#!/usr/bin/env python3
"""CAPERS original soundtrack: scores written as code, rendered to .ogg.

Every note below was written for CAPERS (CC0). The script writes a standard
MIDI file per cue, renders it with FluidSynth + the FluidR3_GM soundfont
(MIT license), masters it (loudness target, peak limiter, seamless loop cut)
and encodes Ogg Vorbis with ffmpeg. It then decodes each .ogg again and
prints measurements (length, loudness, true peak, clipping, loop seam).

Needs: python3 + numpy, fluidsynth, ffmpeg, FluidR3_GM.sf2
  (Ubuntu: apt install fluidsynth fluid-soundfont-gm ffmpeg)

Usage:
  python3 tools/audio/capers_score.py            # all cues
  python3 tools/audio/capers_score.py chase_loop # one cue
  SF2=/path/to/FluidR3_GM.sf2 python3 tools/audio/capers_score.py
"""
import os, re, struct, subprocess, sys, tempfile
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "game", "assets", "audio", "music")
MIDI_DIR = os.path.join(ROOT, "tools", "audio", "midi")
SF2 = os.environ.get("SF2", "/usr/share/sounds/sf2/FluidR3_GM.sf2")
SR = 44100
PPQ = 480
DRUMS = 9  # MIDI channel 10

# General MIDI programs used
VIBES, GLOCK, XYLO, EPIANO = 11, 9, 13, 4
GUITAR, ABASS, EBASS = 27, 32, 33
PIZZ, TIMPANI, STRINGS = 45, 47, 48
TRUMPET, TROMBONE, TUBA, MUTED_TPT, BRASS = 56, 57, 58, 59, 61
ALTO_SAX, BASSOON, CLARINET, FLUTE = 65, 70, 71, 73
# General MIDI percussion keys
KICK, STICK, SNARE, CLAP, HAT, PEDAL, OPEN_HAT = 36, 37, 38, 39, 42, 44, 46
CRASH, RIDE, TAMB, VIBRASLAP, MARACAS, CLAVES = 49, 51, 54, 58, 70, 75
WOOD_HI, WOOD_LO, TRIANGLE = 76, 77, 81
TOM_HI, TOM_MID, TOM_LO, TOM_FLOOR = 50, 47, 45, 41

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def pitch(name):
    m = re.fullmatch(r"([A-G])([#b]?)(-?\d)", name)
    if not m:
        raise ValueError("bad note " + name)
    return 12 * (int(m.group(3)) + 1) + NOTE[m.group(1)] + {"#": 1, "b": -1, "": 0}[m.group(2)]


class Cue:
    """One piece of music: a tempo, a length in beats and a list of events."""

    def __init__(self, name, bpm, beats, swing=False, loop=True, tail=0.0, lufs=-16.0, seed=1):
        self.name, self.bpm, self.beats = name, bpm, beats
        self.swing, self.loop, self.tail, self.lufs = swing, loop, tail, lufs
        self.rng = np.random.default_rng(seed)
        self.setup = []   # (channel, program, volume, pan, reverb)
        self.notes = []   # (start_beat, end_beat, channel, key, velocity)
        self.bends = []   # (beat, channel, value -1..1)

    def inst(self, ch, program, vol=100, pan=64, reverb=40):
        self.setup.append((ch, program, vol, pan, reverb))
        return ch

    def _t(self, beat):
        """Swing: the off-beat eighth lands on the last triplet of the beat."""
        if not self.swing:
            return beat
        whole, f = divmod(beat, 1.0)
        return whole + (f * 4 / 3 if f < 0.5 else 2 / 3 + (f - 0.5) * 2 / 3)

    def note(self, ch, key, start, dur, vel=80, gate=0.9):
        vel = int(np.clip(vel + self.rng.integers(-5, 6), 1, 127))
        late = self.rng.uniform(0, 0.012) * self.bpm / 60  # up to 12 ms late, never early
        a = self._t(start) + late
        b = max(a + 0.05, self._t(start) + (self._t(start + dur) - self._t(start)) * gate)
        self.notes.append((a, b, ch, key, vel))

    def seq(self, ch, start, text, vel=80, gate=0.9, tr=0):
        """Play 'D4:.5 r:1 F3+A3:2 E4:1!' one token after another. '+' = chord,
        'r' = rest, '!' = accent, a bare number is a percussion key."""
        t = start
        for tok in text.split():
            body, dur = tok.rstrip("!").split(":")
            dur = float(dur)
            v = vel + (18 if tok.endswith("!") else 0)
            if body != "r":
                for n in body.split("+"):
                    key = int(n) if n.isdigit() else pitch(n) + tr
                    self.note(ch, key, t, dur, v, gate)
            t += dur
        return t

    def bend(self, ch, beat, value):
        self.bends.append((beat, ch, value))

    # ---- MIDI file -------------------------------------------------------
    def midi_bytes(self, repeats=1):
        ev = []  # (tick, order, bytes)
        for ch, prog, vol, pan, rev in self.setup:
            ev.append((0, 0, bytes([0xB0 | ch, 7, vol])))
            ev.append((0, 0, bytes([0xB0 | ch, 10, pan])))
            ev.append((0, 0, bytes([0xB0 | ch, 91, rev])))
            ev.append((0, 0, bytes([0xB0 | ch, 93, 0])))
            ev.append((0, 1, bytes([0xC0 | ch, prog])))
        for r in range(repeats):
            off = r * self.beats
            for a, b, ch, key, vel in self.notes:
                ev.append((round((a + off) * PPQ), 3, bytes([0x90 | ch, key, vel])))
                ev.append((round((b + off) * PPQ), 2, bytes([0x80 | ch, key, 0])))
            for beat, ch, val in self.bends:
                v = int(np.clip(8192 + val * 8191, 0, 16383))
                ev.append((round((beat + off) * PPQ), 2, bytes([0xE0 | ch, v & 127, v >> 7])))
        end = round((self.beats * repeats + self.tail * self.bpm / 60) * PPQ)
        ev.append((end, 4, bytes([0xB0, 123, 0])))
        ev.sort(key=lambda e: (e[0], e[1]))

        def vlq(n):
            out = [n & 127]
            while n > 127:
                n >>= 7
                out.append((n & 127) | 128)
            return bytes(reversed(out))

        us = round(60_000_000 / self.bpm)
        trk = b"\x00\xff\x51\x03" + us.to_bytes(3, "big")
        last = 0
        for tick, _, data in ev:
            trk += vlq(tick - last) + data
            last = tick
        trk += b"\x00\xff\x2f\x00"
        return b"MThd" + struct.pack(">IHHH", 6, 0, 1, PPQ) + b"MTrk" + struct.pack(">I", len(trk)) + trk

    @property
    def samples(self):
        return round(self.beats * 60 / self.bpm * SR)


# ===========================================================================
# 1. STEALTH LOOP  "Tiptoe Protocol"  - D minor, swing, 104 BPM, 32 bars AABA
# ===========================================================================
def stealth_loop():
    c = Cue("stealth_loop", 104, 32 * 4, swing=True, seed=11)
    bass = c.inst(0, ABASS, 100, 64, 20)
    pizz = c.inst(1, PIZZ, 104, 44, 50)
    vib = c.inst(2, VIBES, 112, 86, 60)
    tpt = c.inst(3, MUTED_TPT, 100, 78, 50)
    bsn = c.inst(4, BASSOON, 96, 52, 40)
    glk = c.inst(5, GLOCK, 110, 96, 60)
    clar = c.inst(6, CLARINET, 100, 36, 45)
    c.inst(DRUMS, 40, 127, 64, 30)  # brush kit

    bass_a = ["D2:1 r:1 A2:1 r:1", "D2:1 F2:1 G2:1 G#2:1", "G2:1 r:1 D3:1 r:1", "A2:1 G2:1 F2:1 E2:1",
              "D2:1 r:1 A2:1 r:1", "Bb2:1 r:1 F2:1 Ab2:1", "A2:1 r:1 E2:1 r:1", "A2:1 C#3:1 E3:1 r:1"]
    bass_a2 = bass_a[:6] + ["A2:1 r:1 E2:1 r:1", "D2:1 r:2 A2:1"]
    bass_b = ["G2:1 r:1 Bb2:1 r:1", "G2:1 A2:1 Bb2:1 B2:1", "D3:1 r:1 A2:1 r:1", "D3:1 C3:1 Bb2:1 A2:1",
              "E2:1 r:1 G#2:1 r:1", "E2:1 G#2:1 B2:1 D3:1", "A2:1 r:1 E2:1 r:1", "A2:1 r:3"]
    mel_a = ["r:1 D4:.5 F4:.5 A4:.5 G#4:.5 A4:1", "r:.5 C5:.5 A4:.5 F4:.5 D4:1 r:1",
             "r:1 G4:.5 Bb4:.5 D5:.5 C#5:.5 D5:1", "r:.5 E5:.5 C#5:.5 A4:.5 G4:.5 E4:.5 C#4:1",
             "r:1 D4:.5 F4:.5 A4:.5 G#4:.5 A4:.5 C5:.5", "D5:1! r:.5 Bb4:.5 Ab4:1 F4:1",
             "E4:.5 r:.5 A4:.5 r:.5 C#5:.5 r:.5 E5:1!", "r:4"]
    mel_a2 = mel_a[:4] + ["D5:.5 D5:.5 r:.5 C5:.5 A4:1 F4:1", "Bb4:.5 Ab4:.5 F4:.5 D4:.5 Bb3:1 r:1",
                          "r:.5 A3:.5 C#4:.5 E4:.5 G4:1 E4:1", "D4:1! r:3"]
    mel_b = ["r:.5 G3:.5 Bb3:.5 D4:.5 r:.5 D4:.5 C#4:.5 D4:.5", "G4:1! r:.5 F4:.5 D4:1 r:1",
             "r:.5 F3:.5 A3:.5 D4:.5 r:.5 D4:.5 C#4:.5 D4:.5", "F4:1! r:.5 E4:.5 D4:1 r:1",
             "r:.5 E3:.5 G#3:.5 B3:.5 D4:1 r:.5 B3:.5", "G#3:.5 B3:.5 D4:.5 F4:.5 E4:1! r:1",
             "r:.5 A3:.5 C#4:.5 E4:.5 G4:1 r:.5 E4:.5", "Bb4:1! A4:1 r:2"]
    plinks_b = [None, "r:3 Bb5:.5 D6:.5", None, "r:3 A5:.5 F5:.5", None, "r:3 G#5:.5 B5:.5", None, None]
    voic = {"Dm": "A3+B3+D4+F4", "Gm": "G3+Bb3+D4+E4", "A7": "G3+Bb3+C#4+E4",
            "Bb7": "Ab3+C4+D4+F4", "E7": "G#3+B3+D4+F4"}
    ch_a = ["Dm", "Dm", "Gm", "A7", "Dm", "Bb7", "A7", "A7"]
    ch_a2 = ch_a[:7] + ["Dm"]
    ch_b = ["Gm", "Gm", "Dm", "Dm", "E7", "E7", "A7", "A7"]

    def section(first_bar, bassline, chords, stop_bar=7):
        for i in range(8):
            t = (first_bar + i) * 4
            c.seq(bass, t, bassline[i], 92, 0.7)
            if i == stop_bar:
                continue
            v = voic[chords[i]]
            c.seq(vib, t, f"r:1.5 {v}:.5 r:1 {v}:1", 68, 0.6)
            c.seq(DRUMS, t, f"{HAT}:1! {HAT}:.5! {HAT}:.5 {HAT}:1! {HAT}:.5! {HAT}:.5", 56)
            c.seq(DRUMS, t, f"{KICK}:1 {STICK}:1 r:1 {STICK}:1", 76)

    # A (bars 1-8): pizzicato tune, muted-trumpet answer in the stop-time bar
    section(0, bass_a, ch_a)
    for i, m in enumerate(mel_a):
        c.seq(pizz, i * 4, m, 88, 0.6)
    c.seq(tpt, 7 * 4, "r:1 A4:.5 Bb4:.5 A4:.5 F4:.5 E4:1", 80, 0.8)
    c.seq(DRUMS, 7 * 4, f"{KICK}:1 r:2 {WOOD_HI}:.5 {WOOD_LO}:.5", 62)

    # A' (bars 9-16): clarinet shadows the tune an octave down
    section(8, bass_a2, ch_a2)
    for i, m in enumerate(mel_a2):
        c.seq(pizz, (8 + i) * 4, m, 90, 0.6)
        c.seq(clar, (8 + i) * 4, m, 62, 0.75, tr=-12)
    c.seq(DRUMS, 15 * 4, f"{KICK}:1 {WOOD_HI}:.5 {WOOD_LO}:.5 {WOOD_HI}:.5 {WOOD_LO}:.5 {VIBRASLAP}:1", 60)

    # B (bars 17-24): bassoon takes over, pizzicato plinks answer
    section(16, bass_b, ch_b)
    for i, m in enumerate(mel_b):
        c.seq(bsn, (16 + i) * 4, m, 88, 0.7)
        if plinks_b[i]:
            c.seq(pizz, (16 + i) * 4, plinks_b[i], 78, 0.5)
        if i != 7:
            c.seq(DRUMS, (16 + i) * 4, f"r:2.5 {CLAVES}:.5 r:1", 48)
    c.seq(tpt, 23 * 4, "Bb4:1! A4:1 r:2", 78, 0.8)
    c.seq(DRUMS, 23 * 4, f"{KICK}:1 r:1 {WOOD_LO}:.5 {WOOD_LO}:.5 {WOOD_HI}:.5 {WOOD_HI}:.5", 64)

    # A'' (bars 25-32): full crew - glockenspiel on top, trumpet replies
    section(24, bass_a2, ch_a2)
    for i, m in enumerate(mel_a2):
        c.seq(pizz, (24 + i) * 4, m, 92, 0.6)
        c.seq(glk, (24 + i) * 4, m, 78, 0.9, tr=12)
    c.seq(tpt, 25 * 4, "r:3 A4:.5 D5:.5", 72, 0.7)
    c.seq(tpt, 29 * 4, "r:3 D5:.5 F5:.5", 72, 0.7)
    c.seq(DRUMS, 31 * 4, f"{KICK}:1 {WOOD_HI}:.5 {WOOD_LO}:.5 {WOOD_HI}:.5 {WOOD_LO}:.5 {TRIANGLE}:1", 60)
    return c


# ===========================================================================
# 2. CHASE LOOP  "Leg It!"  - E minor, straight, 168 BPM, 32 bars AABA
# ===========================================================================
def chase_loop():
    c = Cue("chase_loop", 168, 32 * 4, seed=22)
    bass = c.inst(0, EBASS, 100, 64, 10)
    tpt = c.inst(1, TRUMPET, 112, 50, 45)
    brs = c.inst(2, BRASS, 80, 78, 45)
    gtr = c.inst(3, GUITAR, 112, 92, 25)
    xyl = c.inst(4, XYLO, 120, 36, 40)
    sax = c.inst(5, ALTO_SAX, 78, 72, 40)
    c.inst(DRUMS, 0, 104, 64, 25)

    root = {"Em": 40, "C7": 36, "B7": 35, "Am": 33, "F#7": 42}
    steps = {"m": [0, 0, 12, 0, 3, 0, 7, 10], "7": [0, 0, 12, 0, 4, 0, 7, 10]}
    skank = {"Em": "G3+B3+E4", "C7": "G3+Bb3+E4", "B7": "F#3+A3+D#4", "Am": "A3+C4+E4", "F#7": "F#3+A#3+E4"}
    stab = {"Em": "E4+G4+B4", "C7": "E4+G4+Bb4", "B7": "D#4+F#4+A4", "Am": "E4+A4+C5", "F#7": "E4+F#4+A#4"}
    ch_a = [["Em"], ["Em"], ["C7"], ["B7"], ["Em"], ["Em"], ["C7", "B7"], ["Em"]]
    ch_b = [["Am"], ["Am"], ["Em"], ["Em"], ["F#7"], ["F#7"], ["B7"], ["B7"]]
    mel_a = ["E5:.5! r:.5 E5:.5 G5:.5 B5:1! A5:.5 G5:.5", "E5:.5 r:.5 D5:.5 E5:.5! r:2",
             "E5:.5! r:.5 E5:.5 G5:.5 Bb5:1! A5:.5 G5:.5", "F#5:.5 r:.5 D#5:.5 F#5:.5 A5:.5 F#5:.5 D#5:.5 B4:.5",
             "E5:.5! r:.5 E5:.5 G5:.5 B5:1! A5:.5 G5:.5", "E5:.5 G5:.5 B5:.5 E6:.5! r:2",
             "C6:.5! Bb5:.5 G5:.5 E5:.5 B5:.5! A5:.5 F#5:.5 D#5:.5", "E5:1! r:3"]
    mel_b = ["A5:1.5! C6:.5 E6:1 D6:.5 C6:.5", "A5:.5 r:.5 A5:.5 C6:.5 A5:2",
             "G5:1.5! B5:.5 E6:1 D6:.5 B5:.5", "G5:.5 r:.5 G5:.5 B5:.5 G5:2",
             "F#5:.5 A#5:.5 C#6:.5 E6:.5 F#6:1! E6:1", "C#6:.5 A#5:.5 F#5:.5 A#5:.5 C#6:1 r:1",
             "B5:.5 B5:.5 r:.5 B5:.5 B5:.5 r:.5 B5:.5 B5:.5", "D#6:.5 D#6:.5 r:.5 D#6:.5 F#6:1! r:1"]
    runs = {1: "r:2 B5:.25 A5:.25 G5:.25 E5:.25 D5:.25 E5:.25 G5:.25 B5:.25",
            5: "r:2 E6:.25 D6:.25 B5:.25 A5:.25 G5:.25 A5:.25 B5:.25 D6:.25",
            7: "r:2 E5:.25 F5:.25 F#5:.25 G5:.25 G#5:.25 A5:.25 A#5:.25 B5:.25"}
    fill = f"{TOM_HI}:.25 {TOM_HI}:.25 {TOM_MID}:.25 {TOM_MID}:.25 {TOM_LO}:.25 {TOM_LO}:.25 {TOM_FLOOR}:.25 {SNARE}:.25!"

    def rhythm(first_bar, chords, ride=False, tamb=False):
        for i in range(8):
            t = (first_bar + i) * 4
            halves = chords[i] * (2 // len(chords[i]))
            for h, name in enumerate(halves):  # bass: driving eighths
                pat = steps["m" if name.endswith("m") else "7"]
                if len(chords[i]) == 2:
                    pat = [0, 0, 12, 0, 0, 0, 12, 10]
                for k in range(4):
                    c.note(bass, root[name] + pat[h * 4 + k], t + h * 2 + k * 0.5, 0.5, 96 if k == 0 else 84, 0.8)
                for k in range(2):         # guitar: off-beat skank
                    c.seq(gtr, t + h * 2 + k, f"r:.5 {skank[name]}:.5", 86, 0.45)
            c.seq(brs, t, f"{stab[halves[0]]}:.5!", 78, 0.6)
            if i % 2 == 1 and i != 7:
                c.seq(brs, t + 3.5, f"{stab[halves[1]]}:.5!", 80, 0.7)
            last = i == 7
            c.seq(DRUMS, t, f"{KICK}:1.5 {KICK}:.5 {KICK}:1" + ("" if last else f" r:.5 {KICK}:.5"), 96)
            c.seq(DRUMS, t, f"r:1 {SNARE}:1!" + ("" if last else f" r:1 {SNARE}:1!"), 84)
            top = RIDE if ride else HAT
            for k in range(4 if last else 8):
                c.note(DRUMS, top, t + k * 0.5, 0.5, 66 if k % 2 == 0 else 46)
            if tamb and not last:
                c.seq(DRUMS, t, f"r:.5 {TAMB}:1 {TAMB}:1 {TAMB}:1 {TAMB}:.5", 52)
            if last:
                c.seq(DRUMS, t + 2, fill, 82)
        c.note(DRUMS, CRASH, first_bar * 4, 2, 92)

    # A (1-8): trumpet tune, xylophone runs in the gaps
    rhythm(0, ch_a)
    # A' (9-16): alto sax doubles the tune an octave down
    rhythm(8, ch_a)
    # B (17-24): long climbing phrases over ride cymbal, brass pads
    rhythm(16, ch_b, ride=True)
    # A'' (25-32): everyone, xylophone on top, tambourine
    rhythm(24, ch_a, tamb=True)
    for sec in (0, 8, 24):
        for i, m in enumerate(mel_a):
            t = (sec + i) * 4
            c.seq(tpt, t, m, 92, 0.8)
            if sec == 8:
                c.seq(sax, t, m, 78, 0.8, tr=-12)
            if sec == 24:
                c.seq(xyl, t, m, 92, 0.7, tr=12)
                c.seq(sax, t, m, 74, 0.8, tr=-12)
            elif i in runs:
                c.seq(xyl, t, runs[i], 96, 0.7)
    for i, m in enumerate(mel_b):
        t = (16 + i) * 4
        c.seq(tpt, t, m, 94, 0.85)
        c.seq(sax, t, f"{stab[ch_b[i][0]]}:4", 60, 0.95, tr=-12)
        if i in (1, 3, 5):
            c.seq(xyl, t, "r:3 E6:.25 B5:.25 G5:.25 E5:.25", 74, 0.7)
    for k in range(8):  # snare build into the last A
        c.note(DRUMS, SNARE, 23 * 4 + 2 + k * 0.25, 0.25, 50 + k * 8)
    return c


# ===========================================================================
# 3. MENU THEME  "The Crew"  - G minor, 112 BPM, 16 bars, laid-back heist funk
# ===========================================================================
def menu_theme():
    c = Cue("menu_theme", 112, 16 * 4, seed=33)
    bass = c.inst(0, EBASS, 100, 64, 15)
    ep = c.inst(1, EPIANO, 98, 44, 45)
    vib = c.inst(2, VIBES, 124, 80, 60)
    flt = c.inst(3, FLUTE, 96, 56, 55)
    brs = c.inst(4, BRASS, 76, 72, 50)
    c.inst(DRUMS, 32, 98, 64, 30)  # jazz kit

    prog = ["Gm7", "C9", "Gm7", "C9", "Eb", "D7#9", "Gm7", "D7"]
    bassline = {"Gm7": "G2:1! r:.5 G2:.5 Bb2:.5 C3:.5 D3:.5 F3:.5", "C9": "C3:1! r:.5 C3:.5 E3:.5 G3:.5 Bb2:.5 B2:.5",
                "Eb": "Eb2:1! r:.5 Eb2:.5 G2:.5 Bb2:.5 D3:.5 Eb3:.5", "D7#9": "D2:1! r:.5 D2:.5 F#2:.5 A2:.5 C3:.5 D3:.5",
                "D7": "D2:1! r:.5 D2:.5 F#2:.5 A2:.5 C3:.5 F#2:.5"}
    voic = {"Gm7": "F3+Bb3+D4", "C9": "E3+Bb3+D4", "Eb": "G3+Bb3+D4", "D7#9": "F#3+C4+F4", "D7": "F#3+C4+E4"}
    mel1 = ["r:.5 D5:.5 F5:.5 G5:.5 r:.5 Bb5:.5 G5:1", "r:.5 E5:.5 G5:.5 A5:.5 G5:.5 E5:.5 D5:1",
            "r:.5 D5:.5 F5:.5 G5:.5 r:.5 Bb5:.5 D6:1!", "C6:.5 Bb5:.5 G5:.5 E5:.5 G5:2",
            "r:.5 Bb5:.5 G5:.5 Eb5:.5 D5:1 Bb4:1", "r:.5 A4:.5 C5:.5 D5:.5 F5:1 F#5:1",
            "G5:1.5! F5:.5 D5:.5 Bb4:.5 G4:1", "r:4"]
    mel2 = ["G5:.5! r:.5 Bb5:.5 G5:.5 r:.5 D6:.5 Bb5:1", "A5:.5 r:.5 G5:.5 E5:.5 r:.5 D5:.5 E5:1",
            "G5:.5! r:.5 Bb5:.5 G5:.5 r:.5 D6:.5 F6:1!", "E6:.5 D6:.5 Bb5:.5 G5:.5 A5:2",
            "r:.5 G5:.5 Bb5:.5 D6:.5 Eb6:1! D6:.5 Bb5:.5", "A5:1 F#5:.5 A5:.5 C6:1 r:1",
            "Bb5:.5 G5:.5 r:.5 D5:.5 G5:2", "r:4"]
    hits = "r:1.5 F#4+A4+C5+D5:.5! r:.5 F#4+A4+C5+D5:.5 F#4+A4+C5+E5:.5! r:.5"
    for bar in range(16):
        t, name = bar * 4, prog[bar % 8]
        c.seq(bass, t, bassline[name], 90, 0.75)
        c.seq(ep, t, f"{voic[name]}:1.5 {voic[name]}:.5 r:1.5 {voic[name]}:.5", 62, 0.8)
        c.seq(DRUMS, t, f"{KICK}:1.5 {KICK}:.5 {KICK}:.5 r:1 {KICK}:.5", 86)
        c.seq(DRUMS, t, f"r:1 {SNARE}:1 r:1 {SNARE}:1", 74)
        c.seq(DRUMS, t, f"{HAT}:.5! {HAT}:.5 {HAT}:.5! {HAT}:.5 {HAT}:.5! {HAT}:.5 {HAT}:.5! {OPEN_HAT}:.5", 44)
        for k in range(16):
            c.note(DRUMS, MARACAS, t + k * 0.25, 0.25, 30 if k % 4 else 42)
        c.seq(vib, t, mel1[bar] if bar < 8 else mel2[bar - 8], 100, 0.9)
        if bar >= 8:
            c.seq(flt, t, mel2[bar - 8], 74, 0.85)
        if bar % 8 == 7:
            c.seq(brs, t, hits, 82, 0.6)
            c.seq(DRUMS, t + 3, f"{TOM_MID}:.25 {TOM_MID}:.25 {TOM_LO}:.25 {TOM_LO}:.25", 70)
        if bar % 8 == 0:
            c.note(DRUMS, CRASH, t, 2, 62)
    return c


# ===========================================================================
# 4. VICTORY STING  "Got Away With It"  - C major, 152 BPM, about 6 s
# ===========================================================================
def victory_sting():
    c = Cue("victory_sting", 152, 9.5, loop=False, tail=3.2, lufs=-14.0, seed=44)
    tpt = c.inst(0, TRUMPET, 120, 54, 55)
    brs = c.inst(1, BRASS, 84, 74, 55)
    tba = c.inst(2, TUBA, 100, 64, 40)
    glk = c.inst(3, GLOCK, 110, 90, 65)
    tim = c.inst(4, TIMPANI, 100, 40, 50)
    c.inst(DRUMS, 0, 100, 64, 40)
    third = 1 / 3
    c.seq(tpt, 0, f"G4:{third} C5:{third} E5:{third} G5:1.5! G5:.5 Ab5:1! Bb5:1! C6:3! r:.5 C6:.5!", 100, 0.92)
    c.seq(brs, 1, "E4+G4+C5:1.5! E4+G4+C5:.5 Eb4+Ab4+C5:1! F4+Bb4+D5:1! E4+G4+C5+E5:3! r:.5 E4+G4+C5+D5:.5!", 92, 0.9)
    c.seq(tba, 1, "C2:2! Ab1:1 Bb1:1 C2:3! r:.5 C2:.5!", 96, 0.9)
    c.seq(glk, 5, "C6:.25 E6:.25 G6:.25 C7:.25 G6:.25 E6:.25 G6:.25 C7:.25 E7:1 r:1.5 C7:.5!", 84, 1.0)
    for k in range(12):  # timpani roll under the held chord
        c.note(tim, pitch("C3") if k % 2 == 0 else pitch("G2"), 5 + k * 0.25, 0.25, 58 + k * 3)
    c.seq(tim, 0, "G2:1 C3:1! r:3 r:3.5 C3:.5!", 92, 1.0)
    c.seq(DRUMS, 0, f"{SNARE}:{third} {SNARE}:{third} {SNARE}:{third} {CRASH}:4! {CRASH}:3.5! {CRASH}:.5!", 90)
    c.seq(DRUMS, 1, f"{KICK}:2 {KICK}:1 {KICK}:1 {KICK}:3.5 {KICK}:.5", 96)
    return c


# ===========================================================================
# 5. FAIL STING  "Busted"  - D minor, 96 BPM, about 6 s, deflating and silly
# ===========================================================================
def fail_sting():
    c = Cue("fail_sting", 96, 8.5, loop=False, tail=2.5, lufs=-14.0, seed=55)
    tpt = c.inst(0, MUTED_TPT, 118, 76, 50)
    tbn = c.inst(1, TROMBONE, 104, 50, 50)
    tba = c.inst(2, TUBA, 104, 64, 35)
    bsn = c.inst(3, BASSOON, 96, 44, 40)
    pzz = c.inst(4, PIZZ, 122, 84, 55)
    c.inst(DRUMS, 0, 96, 64, 35)
    c.seq(tpt, 0, "A4:.5! F4:.5 D4:.5 r:.5 Bb4:.5 F4:.5 C#4:1", 92, 0.8)
    # trombone droops: a long note sliding down two semitones, twice
    c.seq(tbn, 1.5, "F3:1.5! r:.5 E3:2.5!", 96, 0.97)
    for k in range(13):
        c.bend(tbn, 2.0 + k / 12, -k / 12)           # first slide (F down to Eb)
    c.bend(tbn, 3.4, 0)
    for k in range(25):
        c.bend(tbn, 4.2 + k / 16, -k / 24)           # second, longer slide
    c.seq(bsn, 4, "r:2 D3:.5 A2:.5", 88, 0.55)
    c.seq(tba, 4, "r:3 D2:1!", 100, 0.8)
    c.seq(pzz, 7, "r:1 D6:.5", 76, 0.5)
    c.seq(DRUMS, 0, f"r:3.5 {VIBRASLAP}:2.5 r:1 {KICK}:1! {TRIANGLE}:.5", 84)
    return c


CUES = {f.__name__: f for f in (stealth_loop, chase_loop, menu_theme, victory_sting, fail_sting)}


# ---- rendering and mastering ----------------------------------------------
def run(cmd, **kw):
    return subprocess.run(cmd, check=True, capture_output=True, **kw)


def decode(path):
    raw = run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"]).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)


def loudness(x):
    """Integrated LUFS and true peak (dBTP), measured by ffmpeg's EBU R128 meter."""
    p = subprocess.run(["ffmpeg", "-v", "info", "-nostats", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                        "-af", "ebur128=peak=true", "-f", "null", "-"],
                       input=x.astype(np.float32).tobytes(), capture_output=True).stderr.decode()
    tail = p[p.rindex("Summary:"):]
    return float(re.search(r"I:\s+(-?[\d.]+) LUFS", tail).group(1)), float(re.search(r"Peak:\s+(-?[\d.]+) dBFS", tail).group(1))


def limit(x, ceiling):
    """Look-ahead peak limiter: gain follows the loudest sample in a +-8 ms window."""
    blk = 32
    n = len(x) // blk * blk
    peak = np.abs(x[:n]).max(axis=1).reshape(-1, blk).max(axis=1)
    need = np.minimum(1.0, ceiling / np.maximum(peak, 1e-9))
    w = 11
    pad = np.pad(need, w, mode="edge")
    low = np.min(np.lib.stride_tricks.sliding_window_view(pad, 2 * w + 1), axis=1)
    smooth = np.convolve(np.pad(low, w, mode="edge"), np.hanning(2 * w + 1) / np.hanning(2 * w + 1).sum(), "valid")
    smooth = np.minimum(smooth, low + (1 - low) * 0.5)
    g = np.interp(np.arange(len(x)), np.arange(len(smooth)) * blk + blk / 2, smooth)
    y = x * g[:, None]
    return np.clip(y, -ceiling, ceiling)


def master(cue, x):
    n = cue.samples
    if cue.loop:
        # Rendered three times in a row; keep the middle pass so the reverb tail of
        # the last bar is already ringing under the first bar. The final 30 ms
        # cross-fades into the audio that came just before the loop start, so the
        # last sample runs straight into the first.
        k = int(0.030 * SR)
        y = x[n:2 * n].copy()
        f = np.linspace(0, 1, k)[:, None]
        y[-k:] = y[-k:] * (1 - f) + x[n - k:n] * f
    else:
        y = x[: n + int(cue.tail * SR)].copy()
        k = int(0.4 * SR)
        y[-k:] *= np.linspace(1, 0, k)[:, None] ** 2
    lufs, _ = loudness(np.tile(y, (2, 1)) if cue.loop else y)
    y *= 10 ** ((cue.lufs - lufs) / 20)
    for _ in range(3):  # limit to -1.5 dBFS, then top the loudness back up
        y = limit(y, 10 ** (-1.5 / 20))
        lufs, _ = loudness(y)
        if abs(cue.lufs - lufs) < 0.15:
            break
        y *= 10 ** ((cue.lufs - lufs) / 20)
    return limit(y, 10 ** (-1.5 / 20))


def check(cue, path, src):
    y = decode(path)
    lufs, tp = loudness(y)
    want = len(src)
    mono = y.mean(axis=1)
    rms = 20 * np.log10(np.sqrt((mono ** 2).mean()) + 1e-12)
    rep = {"seconds": round(len(y) / SR, 3), "samples": len(y), "expected": want, "LUFS": lufs, "true_peak_dB": tp,
           "sample_peak_dB": round(20 * np.log10(np.abs(y).max()), 2), "clipped": int((np.abs(y) >= 0.999).sum()),
           "rms_dB": round(rms, 1)}
    win = int(0.4 * SR)
    frames = np.sqrt((mono[: len(mono) // win * win].reshape(-1, win) ** 2).mean(axis=1))
    rep["quietest_400ms_dB"] = round(20 * np.log10(frames.min() + 1e-12), 1)
    if cue.loop:
        step = np.abs(np.diff(y, axis=0)).max(axis=1)
        jump = np.abs(y[0] - y[-1]).max()
        rep["seam_jump"] = round(float(jump), 5)
        rep["typical_step_p99"] = round(float(np.percentile(step, 99)), 5)
        rep["seam_ok"] = bool(jump <= np.percentile(step, 99))
        # level either side of the seam vs the level across every other bar line
        b = int(0.25 * SR)
        e = lambda a: np.sqrt((a ** 2).mean()) + 1e-12
        rep["seam_level_step_dB"] = round(20 * np.log10(e(mono[:b]) / e(mono[-b:])), 1)
        bar = round(4 * 60 / cue.bpm * SR)
        steps = [20 * np.log10(e(mono[i:i + b]) / e(mono[i - b:i])) for i in range(bar, len(mono) - b, bar)]
        rep["bar_line_level_step_dB_range"] = [round(min(steps), 1), round(max(steps), 1)]
    return rep


def build(name):
    cue = CUES[name]()
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(MIDI_DIR, exist_ok=True)
    with open(os.path.join(MIDI_DIR, name + ".mid"), "wb") as f:
        f.write(cue.midi_bytes(1))
    with tempfile.TemporaryDirectory() as tmp:
        mid, wav = os.path.join(tmp, "a.mid"), os.path.join(tmp, "a.wav")
        with open(mid, "wb") as f:
            f.write(cue.midi_bytes(3 if cue.loop else 1))
        run(["fluidsynth", "-ni", "-q", "-g", "0.5", "-r", str(SR), "-O", "float", "-T", "wav",
             "-o", "synth.chorus.active=0", "-o", "synth.reverb.room-size=0.55", "-o", "synth.reverb.level=0.7",
             "-o", "synth.reverb.damp=0.3", "-F", wav, SF2, mid])
        y = master(cue, decode(wav))
        out = os.path.join(OUT_DIR, name + ".ogg")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "6", "-map_metadata", "-1",
                        "-metadata", f"title=CAPERS - {name}", "-metadata", "license=CC0-1.0", out],
                       input=y.astype(np.float32).tobytes(), check=True)
    rep = check(cue, out, y)
    print(name, rep, f"{os.path.getsize(out) / 1024:.0f} KB")
    return rep


if __name__ == "__main__":
    for nm in sys.argv[1:] or list(CUES):
        build(nm)
