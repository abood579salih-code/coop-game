"""CAPERS soundtrack engine: score-as-code helpers on top of tools/audio/capers_score.py.

Adds what a whole score needs: a chord track per cue (so bass, comping and a
harmony lint all read the same changes), layered stems that stay sample-locked,
controller swells, multi-section suites with tempo changes, and a measured
report for every file (loudness, peaks, loop seam, melody-vs-band balance).

Instruments: MuseScore_General "MS Basic" soundfont (MIT license), rendered by
FluidSynth. Only the rendered audio ships with the game.
"""
import json, os, re, subprocess, sys, tempfile, urllib.request
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import capers_score as base  # noqa: E402
from capers_score import *  # noqa: F401,F403,E402  (GM names, pitch, SR ...)

ROOT = base.ROOT
OUT_DIR = os.path.join(ROOT, "game", "assets", "audio", "music", "ost")
MIDI_DIR = os.path.join(HERE, "midi")
REPORT = os.path.join(HERE, "report.json")
SF_URL = "https://raw.githubusercontent.com/musescore/MuseScore/v4.4.4/share/sound/MS%20Basic.sf3"
SF = os.environ.get("SF2", "/opt/sf/MS_Basic.sf3")
CEIL = 10 ** (-1.5 / 20)

# More General MIDI names (0-based programs)
PIANO, HONKY, HARPSI, CLAV, CELESTA, MUSICBOX, MARIMBA, TUBBELL = 0, 3, 6, 7, 8, 10, 12, 14
ORGAN, ACCORDION, HARMONICA = 16, 21, 22
NYLON, STEEL, JAZZ_GTR, CLEAN_GTR, OVERDRIVE = 24, 25, 26, 27, 29
FRETLESS, SLAP, SYNBASS = 35, 36, 38
VIOLIN, VIOLA, CELLO, CONTRA, TREMOLO, HARP = 40, 41, 42, 43, 44, 46
SLOW_STR, CHOIR = 49, 52
HORN, SAX_SOP, SAX_TEN, SAX_BARI, OBOE, ENGHORN, PICCOLO, RECORDER, WHISTLE, OCARINA = 60, 64, 66, 67, 68, 69, 72, 74, 78, 79
BASSCLAR = 71  # clarinet, written low
BANJO, KALIMBA, STEELDRUM, WOODBLOCK_P, TAIKO = 105, 108, 114, 115, 116
KIT_STD, KIT_ROOM, KIT_POWER, KIT_JAZZ, KIT_BRUSH, KIT_ORCH = 0, 8, 16, 32, 40, 48
# more percussion keys
RIMSHOT, COWBELL, SPLASH, CHINA, RIDE_BELL, CABASA, SHAKER = 37, 56, 55, 52, 53, 69, 82
BONGO_HI, BONGO_LO, CONGA_HI, CONGA_LO, TIMB_HI, TIMB_LO = 60, 61, 63, 64, 65, 66
GUIRO_S, GUIRO_L, CUICA, TRI_MUTE, SLEIGH, CASTANET, SURDO = 73, 74, 78, 80, 83, 85, 87

QUAL = {"": (0, 4, 7), "m": (0, 3, 7), "6": (0, 4, 7, 9), "m6": (0, 3, 7, 9), "7": (0, 4, 7, 10),
        "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11), "9": (0, 4, 7, 10, 14), "m9": (0, 3, 7, 10, 14),
        "7#9": (0, 4, 7, 10, 15), "7b9": (0, 4, 7, 10, 13), "dim": (0, 3, 6, 9), "m7b5": (0, 3, 6, 10),
        "sus": (0, 5, 7, 10), "aug": (0, 4, 8), "7#5": (0, 4, 8, 10), "add9": (0, 4, 7, 14),
        "69": (0, 4, 7, 9, 14), "mmaj7": (0, 3, 7, 11), "5": (0, 7)}


class Chord:
    def __init__(self, sym):
        m = re.fullmatch(r"([A-G][#b]?)([^/]*)(?:/([A-G][#b]?))?", sym)
        if not m or m.group(2) not in QUAL:
            raise ValueError("bad chord " + sym)
        self.sym = sym
        self.root = pitch(m.group(1) + "0") % 12
        self.iv = QUAL[m.group(2)]
        self.bass = pitch(m.group(3) + "0") % 12 if m.group(3) else self.root
        self.pcs = {(self.root + i) % 12 for i in self.iv}

    def tone(self, k, lo):
        """k-th chord tone (0 root, 1 third, 2 fifth, 3 seventh/sixth) at or above lo."""
        iv = self.iv[k] if k < len(self.iv) else self.iv[k % len(self.iv)] + 12
        r = lo + (self.root - lo) % 12
        return r + iv

    def voicing(self, lo=53, n=4):
        """Close voicing from `lo` up: third and seventh first, then colours, root last."""
        order = list(self.iv[1:]) + [0] if len(self.iv) >= 4 else list(self.iv)
        if len(self.iv) >= 5:
            order = [self.iv[1], self.iv[3], self.iv[4], self.iv[2]]
        keys = sorted({lo + (self.root + i - lo) % 12 for i in order[:n]})
        return keys


class OCue(base.Cue):
    def __init__(self, name, bpm, bars, bar=4.0, title="", use="", key="", **kw):
        super().__init__(name, bpm, bars * bar, **kw)
        self.bar, self.bars, self.title, self.use, self.key = bar, bars, title, use, key
        self.layer = {}      # channel -> layer name
        self.label = {}      # channel -> instrument label for the stem report
        self.mel = set()     # melody channels (lint + balance)
        self.ccs = []        # (beat, channel, controller, value)
        self.chords = []     # (start_beat, end_beat, Chord)
        self.human = 1.0

    # -- setup ---------------------------------------------------------------
    def inst(self, ch, program, vol=100, pan=64, reverb=40, layer="main", mel=False, label=None, bank=0):
        self.setup.append((ch, program, vol, pan, reverb))
        self.layer[ch] = layer
        self.label[ch] = label or f"ch{ch}:p{program}"
        if mel:
            self.mel.add(ch)
        return ch

    def kit(self, program=KIT_STD, vol=100, reverb=30, layer="main"):
        return self.inst(DRUMS, program, vol, 64, reverb, layer, label="drums")

    def cc(self, ch, beat, ctrl, val):
        self.ccs.append((beat, ch, ctrl, int(np.clip(val, 0, 127))))

    def swell(self, ch, b0, b1, v0, v1, ctrl=11, step=0.125):
        n = max(2, int((b1 - b0) / step))
        for k in range(n + 1):
            self.cc(ch, b0 + (b1 - b0) * k / n, ctrl, v0 + (v1 - v0) * k / n)

    # -- harmony -------------------------------------------------------------
    def prog(self, bar0, bars):
        """bars: list of 'Dm6' or 'Bb7 A7' (chords share the bar equally)."""
        for i, text in enumerate(bars):
            syms = text.split()
            w = self.bar / len(syms)
            for k, s in enumerate(syms):
                a = (bar0 + i) * self.bar + k * w
                self.chords.append((a, a + w, Chord(s)))
        self.chords.sort(key=lambda c: c[0])

    def chord_at(self, beat):
        beat = beat % self.beats if self.loop else beat
        for a, b, ch in self.chords:
            if a - 1e-6 <= beat < b - 1e-6:
                return ch
        return None

    def next_chord(self, beat):
        for a, b, ch in self.chords:
            if a > beat + 1e-6:
                return ch
        return self.chords[0][2] if self.chords else None

    # -- writing -------------------------------------------------------------
    def tune(self, ch, bar0, bars, vel=85, gate=0.9, tr=0):
        for i, text in enumerate(bars):
            if text:
                self.seq(ch, (bar0 + i) * self.bar, text, vel, gate, tr)

    def rep(self, ch, bar0, n, text, vel=80, gate=0.9, skip=(), tr=0):
        for i in range(n):
            if i not in skip:
                self.seq(ch, (bar0 + i) * self.bar, text, vel, gate, tr)

    def pat(self, ch, bar0, n, text, vel=80, gate=0.8, lo=33, skip=(), voices=4):
        """Chord-aware pattern. Tokens: R 3 5 7 8 (chord tones from `lo`), A (semitone
        approach to the next chord's root), X (comping voicing from `lo`), r, with
        ':beats' and optional '!' accent, as in seq()."""
        for i in range(n):
            if i in skip:
                continue
            t = (bar0 + i) * self.bar
            for tok in text.split():
                body, dur = tok.rstrip("!").split(":")
                dur = float(dur)
                v = vel + (16 if tok.endswith("!") else 0)
                chd = self.chord_at(t)
                if body != "r" and chd is not None:
                    if body == "X":
                        for k in chd.voicing(lo, voices):
                            self.note(ch, k, t, dur, v, gate)
                    elif body == "A":
                        nxt = self.chord_at(t + dur) or self.next_chord(t)
                        r = lo + (nxt.bass - lo) % 12
                        cur = lo + (chd.bass - lo) % 12
                        self.note(ch, r + (1 if cur > r else -1), t, dur, v, gate)
                    elif body == "R":
                        self.note(ch, lo + (chd.bass - lo) % 12, t, dur, v, gate)
                    elif body == "8":
                        self.note(ch, lo + (chd.bass - lo) % 12 + 12, t, dur, v, gate)
                    else:
                        self.note(ch, chd.tone({"3": 1, "5": 2, "7": 3}[body], lo), t, dur, v, gate)
                t += dur

    def note(self, ch, key, start, dur, vel=80, gate=0.9):
        vel = int(np.clip(vel + self.rng.integers(-4, 5) * self.human, 1, 127))
        late = self.rng.uniform(0, 0.010) * self.bpm / 60 * self.human
        a = self._t(start) + late
        b = max(a + 0.05, self._t(start) + (self._t(start + dur) - self._t(start)) * gate)
        self.notes.append((a, b, ch, key, vel))

    def _t(self, beat):
        if not self.swing:
            return beat
        whole, f = divmod(beat, 1.0)
        s = self.swing if isinstance(self.swing, float) else 2 / 3
        return whole + (f * 2 * s if f < 0.5 else s + (f - 0.5) * 2 * (1 - s))

    # -- MIDI ----------------------------------------------------------------
    def midi_bytes(self, repeats=1, channels=None):
        keep = lambda ch: channels is None or ch in channels
        ev = []
        for ch, prog, vol, pan, rev in self.setup:
            ev.append((0, 0, bytes([0xB0 | ch, 7, vol])))
            ev.append((0, 0, bytes([0xB0 | ch, 10, pan])))
            ev.append((0, 0, bytes([0xB0 | ch, 91, rev])))
            ev.append((0, 0, bytes([0xB0 | ch, 93, 0])))
            ev.append((0, 0, bytes([0xB0 | ch, 11, 127])))
            ev.append((0, 1, bytes([0xC0 | ch, prog])))
        for r in range(repeats):
            off = r * self.beats
            for a, b, ch, key, vel in self.notes:
                if keep(ch):
                    ev.append((round((a + off) * PPQ), 3, bytes([0x90 | ch, key, vel])))
                    ev.append((round((b + off) * PPQ), 2, bytes([0x80 | ch, key, 0])))
            for beat, ch, val in self.bends:
                v = int(np.clip(8192 + val * 8191, 0, 16383))
                ev.append((round((beat + off) * PPQ), 2, bytes([0xE0 | ch, v & 127, v >> 7])))
            for beat, ch, ctrl, val in self.ccs:
                ev.append((round((beat + off) * PPQ), 2, bytes([0xB0 | ch, ctrl, val])))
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

    # -- checks that stand in for ears ----------------------------------------
    def lint(self):
        """Held or accented melody notes that sit a semitone above a chord tone
        (the classic 'wrong note') or outside the chord by a tritone-ish clash."""
        out = []
        for a, b, ch, key, vel in self.notes:
            if ch not in self.mel or b - a < 0.7:
                continue
            chd = self.chord_at(a + 0.02)
            if chd is None:
                continue
            pc = key % 12
            if pc in chd.pcs:
                continue
            if (pc - 1) % 12 in chd.pcs and (pc - chd.root) % 12 not in (1, 3, 8):
                out.append(f"bar {int(a // self.bar) + 1} beat {a % self.bar + 1:.2f} ch{ch} "
                           f"{key} over {chd.sym}")
        return out


def ensure_sf():
    if not os.path.exists(SF):
        os.makedirs(os.path.dirname(SF), exist_ok=True)
        print("downloading soundfont ->", SF)
        urllib.request.urlretrieve(SF_URL, SF)


def render(cue, repeats=1, channels=None, room=0.6, level=0.75):
    ensure_sf()
    with tempfile.TemporaryDirectory() as tmp:
        mid, wav = os.path.join(tmp, "a.mid"), os.path.join(tmp, "a.wav")
        with open(mid, "wb") as f:
            f.write(cue.midi_bytes(repeats, channels))
        base.run(["fluidsynth", "-ni", "-q", "-g", "0.5", "-r", str(SR), "-O", "float", "-T", "wav",
                  "-o", "synth.chorus.active=0", "-o", f"synth.reverb.room-size={room}",
                  "-o", f"synth.reverb.level={level}", "-o", "synth.reverb.damp=0.35",
                  "-o", "synth.reverb.width=0.8", "-o", "synth.polyphony=512", "-F", wav, SF, mid])
        return base.decode(wav)


def cut(cue, x):
    n = cue.samples
    if cue.loop:
        if len(x) < 2 * n + 1:
            x = np.vstack([x, np.zeros((2 * n + 1 - len(x), 2))])
        k = int(0.030 * SR)
        y = x[n:2 * n].copy()
        f = np.linspace(0, 1, k)[:, None]
        y[-k:] = y[-k:] * (1 - f) + x[n - k:n] * f
        return y
    m = n + int(cue.tail * SR)
    if len(x) < m:
        x = np.vstack([x, np.zeros((m - len(x), 2))])
    y = x[:m].copy()
    k = int(0.4 * SR)
    y[-k:] *= np.linspace(1, 0, k)[:, None] ** 2
    return y


def polish(y):
    """Gentle master EQ: clear sub rumble, a little air."""
    from scipy.signal import butter, sosfiltfilt
    y = sosfiltfilt(butter(2, 32, "hp", fs=SR, output="sos"), y, axis=0)
    air = sosfiltfilt(butter(1, 7000, "hp", fs=SR, output="sos"), y, axis=0)
    return y + 0.18 * air


def master(y, target, loop):
    """Returns (mastered, linear gain applied before limiting)."""
    lufs, _ = base.loudness(np.tile(y, (2, 1)) if loop else y)
    g = 10 ** ((target - lufs) / 20)
    z = y * g
    for _ in range(4):
        z = base.limit(y * g, CEIL)
        l2, _ = base.loudness(np.tile(z, (2, 1)) if loop else z)
        if abs(target - l2) < 0.15:
            break
        g *= 10 ** ((target - l2) / 20)
    return base.limit(y * g, CEIL), g


def encode(y, path, title):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", "-map_metadata", "-1",
                    "-metadata", f"title=CAPERS - {title}", "-metadata", "license=CC0-1.0", path],
                   input=y.astype(np.float32).tobytes(), check=True)


def db(x):
    return round(float(20 * np.log10(np.sqrt((x ** 2).mean()) + 1e-12)), 1)


def measure(path, loop, bar_s=None):
    y = base.decode(path)
    lufs, tp = base.loudness(y)
    mono = y.mean(axis=1)
    rep = {"seconds": round(len(y) / SR, 3), "LUFS": lufs, "true_peak_dB": tp,
           "clipped": int((np.abs(y) >= 0.999).sum()), "rms_dB": db(mono),
           "kb": round(os.path.getsize(path) / 1024)}
    win = int(0.5 * SR)
    fr = np.sqrt((mono[: len(mono) // win * win].reshape(-1, win) ** 2).mean(axis=1))
    rep["quietest_500ms_dB"] = round(float(20 * np.log10(fr.min() + 1e-12)), 1)
    rep["loudest_500ms_dB"] = round(float(20 * np.log10(fr.max() + 1e-12)), 1)
    # spectral balance: share of energy below 200 Hz / 200-2k / above 2k
    spec = np.abs(np.fft.rfft(mono[: min(len(mono), SR * 60)])) ** 2
    fq = np.fft.rfftfreq(min(len(mono), SR * 60), 1 / SR)
    tot = spec.sum() + 1e-20
    rep["energy_low_mid_high_%"] = [round(100 * float(spec[fq < 200].sum() / tot)),
                                    round(100 * float(spec[(fq >= 200) & (fq < 2000)].sum() / tot)),
                                    round(100 * float(spec[fq >= 2000].sum() / tot))]
    lr = np.corrcoef(y[:, 0], y[:, 1])[0, 1]
    rep["stereo_corr"] = round(float(lr), 2)
    if loop:
        step = np.abs(np.diff(y, axis=0)).max(axis=1)
        jump = float(np.abs(y[0] - y[-1]).max())
        rep["seam_jump"] = round(jump, 5)
        rep["seam_ok"] = bool(jump <= max(np.percentile(step, 99), 0.004))
        b = int(0.25 * SR)
        rep["seam_level_step_dB"] = round(db(mono[:b]) - db(mono[-b:]), 1)
    return rep


def stems(cue):
    """RMS of every instrument alone, and melody against everything else."""
    out = {}
    for ch in sorted(cue.layer):
        x = render(cue, 1, {ch})
        out[cue.label[ch]] = db(x[: cue.samples].mean(axis=1))
    if cue.mel:
        m = render(cue, 1, cue.mel)[: cue.samples].mean(axis=1)
        o = render(cue, 1, set(cue.layer) - cue.mel)[: cue.samples].mean(axis=1)
        out["melody_minus_band_dB"] = round(db(m) - db(o), 1)
    return out


def build(cue, report, with_stems=False, write_midi=True):
    """Render, master, encode and measure one cue (and its layers, sample-locked)."""
    if write_midi:
        os.makedirs(MIDI_DIR, exist_ok=True)
        with open(os.path.join(MIDI_DIR, cue.name + ".mid"), "wb") as f:
            f.write(cue.midi_bytes(1))
    reps = 3 if cue.loop else 1
    full = polish(cut(cue, render(cue, reps)))
    y, g = master(full, cue.lufs, cue.loop)
    path = os.path.join(OUT_DIR, cue.name + ".ogg")
    encode(y, path, cue.title or cue.name)
    rep = measure(path, cue.loop)
    rep.update({"title": cue.title, "use": cue.use, "key": cue.key, "bpm": cue.bpm, "bars": cue.bars,
                "loop": cue.loop, "lint": cue.lint()})
    layers = sorted(set(cue.layer.values()))
    if len(layers) > 1:
        rep["layers"] = {}
        for name in layers:
            chans = {ch for ch, l in cue.layer.items() if l == name}
            z = base.limit(polish(cut(cue, render(cue, reps, chans))) * g, CEIL)
            p = os.path.join(OUT_DIR, f"{cue.name}__{name}.ogg")
            encode(z, p, f"{cue.title or cue.name} ({name} layer)")
            m = measure(p, cue.loop)
            rep["layers"][name] = {k: m[k] for k in ("seconds", "LUFS", "true_peak_dB", "clipped", "kb") if k in m}
            if cue.loop:
                rep["layers"][name]["seam_ok"] = m["seam_ok"]
    if with_stems:
        rep["stems_dB"] = stems(cue)
    report[cue.name] = rep
    short = {k: rep[k] for k in ("seconds", "LUFS", "true_peak_dB", "clipped", "quietest_500ms_dB",
                                 "energy_low_mid_high_%") if k in rep}
    print(cue.name, short, "seam_ok=%s" % rep.get("seam_ok", "-"), "lint=%d" % len(rep["lint"]),
          rep.get("stems_dB", ""), flush=True)
    for l in rep["lint"]:
        print("   lint:", l)
    return rep


def load_report():
    if os.path.exists(REPORT):
        with open(REPORT) as f:
            return json.load(f)
    return {}


def save_report(rep):
    with open(REPORT, "w") as f:
        json.dump(rep, f, indent=1, sort_keys=True)
