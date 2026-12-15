"""Original CAPERS music loops + alarm siren, synthesized from scratch (no samples).
Usage: python3 -I compose.py OUTDIR"""
import sys, subprocess, numpy as np

SR = 44100
rng = np.random.default_rng(7)
OUT = sys.argv[1]

def hz(m): return 440.0 * 2 ** ((m - 69) / 12)

def env(n, a=0.005, d=0.2, s=0.0, r=0.05, dur=None):
    t = np.arange(n) / SR
    e = np.minimum(1, t / max(a, 1e-4))
    e *= s + (1 - s) * np.exp(-np.maximum(t - a, 0) / max(d, 1e-4))
    if dur is not None:
        e *= np.clip(1 - (t - dur) / r, 0, 1)
    return e

def additive(f, n, harm=8, roll=1.0, detune=0.0):
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k in range(1, harm + 1):
        if f * k > SR / 2.2: break
        amp = (1 / k) ** roll
        y += amp * np.sin(2 * np.pi * f * k * t * (1 + detune) + rng.uniform(0, 6.28))
    return y / 2

def pluck(f, n, bright=0.5):
    # Karplus-Strong string, vectorized per period
    p = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, p)
    buf = np.convolve(buf, np.ones(3) / 3, 'same') * bright + buf * (1 - bright) * 0.3
    out = np.empty(n)
    i = 0
    while i < n:
        k = min(p, n - i)
        out[i:i + k] = buf[:k]
        buf = 0.996 * 0.5 * (buf + np.roll(buf, -1))
        i += k
    return out

def noise(n): return rng.uniform(-1, 1, n)

def hp(x, a=0.95):  # crude high-pass via difference
    return np.concatenate([[0], np.diff(x)]) * a

def kick(n):
    t = np.arange(n) / SR
    f = 50 + 90 * np.exp(-t / 0.03)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.18)

def snare(n):
    t = np.arange(n) / SR
    return (0.6 * hp(noise(n)) + 0.4 * np.sin(2 * np.pi * 185 * t)) * np.exp(-t / 0.09)

def hat(n, dec=0.03):
    t = np.arange(n) / SR
    return hp(hp(noise(n))) * np.exp(-t / dec)

def snap(n):
    t = np.arange(n) / SR
    return hp(noise(n)) * np.exp(-t / 0.015) + 0.3 * np.sin(2 * np.pi * 1800 * t) * np.exp(-t / 0.01)

class Track:
    def __init__(self, bpm, bars):
        self.beat = 60 / bpm
        self.len = int(round(bars * 4 * self.beat * SR))
        self.buf = np.zeros((self.len + SR * 3, 2))
    def add(self, beat_pos, sig, gain=1.0, pan=0.0):
        i = int(round(beat_pos * self.beat * SR))
        l, r = gain * (1 - pan) / 2 * 1.4, gain * (1 + pan) / 2 * 1.4
        self.buf[i:i + len(sig), 0] += sig * l
        self.buf[i:i + len(sig), 1] += sig * r
    def n(self, beats): return int(beats * self.beat * SR)
    def render(self, name, master=0.8):
        y = self.buf[:self.len].copy()
        tail = self.buf[self.len:]
        y[:len(tail)] += tail[:self.len]  # fold overflow so the loop is seamless
        y = np.tanh(y * 1.2) / np.tanh(1.2)
        y = y / np.max(np.abs(y)) * master
        save(name, y)

def save(name, y):
    pcm = (np.clip(y, -1, 1) * 32767).astype('<i2')
    ch = 1 if pcm.ndim == 1 else pcm.shape[1]
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 's16le', '-ar', str(SR), '-ac', str(ch),
                    '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', f'{OUT}/{name}.ogg'], input=pcm.tobytes(), check=True)

# ---------- Stealth: sneaky tiptoe in D minor, 100 bpm, 8 bars ----------
def stealth():
    T = Track(100, 8)
    D = 38  # D2
    # tiptoe bass: staccato plucks on the beat, a chromatic creep in bars 4 and 8
    line = [0, 0, 3, 5, 0, 0, 3, 6, 0, 0, 3, 5, 7, 6, 5, 4,
            0, 0, 3, 5, 0, 0, 3, 6, 0, 0, 3, 5, 8, 7, 6, 5]
    for i, s in enumerate(line):
        n = T.n(0.45)
        T.add(i, pluck(hz(D + s), n, 0.7) * env(n, 0.002, 0.15), 0.9, -0.1)
    for b in range(32):
        if b % 2 == 1: T.add(b, snap(T.n(0.3)), 0.35, 0.3)
        T.add(b + 0.5, hat(T.n(0.2), 0.02), 0.12, 0.4)
        if b % 4 == 3: T.add(b + 0.75, hat(T.n(0.2), 0.015), 0.08, 0.4)
    # muted "vibes" question-mark motif on bars 2, 4, 6, 8
    motif = [(1.0, 74), (1.5, 77), (2.0, 76), (3.0, 73)]
    for bar in (1, 3, 5, 7):
        for off, m in motif:
            mm = m + (3 if bar == 5 and off == 3.0 else 0)
            n = T.n(0.9)
            T.add(bar * 4 + off, (np.sin(2 * np.pi * hz(mm) * np.arange(n) / SR) +
                  0.3 * np.sin(2 * np.pi * hz(mm) * 4 * np.arange(n) / SR)) * env(n, 0.003, 0.25), 0.22, 0.25)
    # low pad drone for tension
    n = T.n(32)
    pad = (additive(hz(D + 12), n, 4, 1.6) + additive(hz(D + 15), n, 4, 1.6, 0.002)) * 0.5
    pad *= 0.6 + 0.4 * np.sin(2 * np.pi * np.arange(n) / n * 4)
    T.add(0, pad, 0.10)
    T.render('stealth_loop', 0.7)

# ---------- Chase: frantic spy-surf romp in D minor, 164 bpm, 8 bars ----------
def chase():
    T = Track(164, 8)
    D = 38
    bass = [0, 0, 12, 0, 10, 0, 7, 8] * 2 + [5, 5, 17, 5, 3, 5, 6, 7] + [0, 0, 12, 0, 13, 12, 10, 7]
    for bar in range(8):
        for i, s in enumerate(bass[(bar % 4) * 8:(bar % 4) * 8 + 8]):
            n = T.n(0.48)
            T.add(bar * 4 + i * 0.5, additive(hz(D + s), n, 10, 1.3) * env(n, 0.003, 0.12, 0.3, 0.03, 0.4), 0.55)
    for b in range(32):
        T.add(b, kick(T.n(0.6)), 0.9)
        if b % 2 == 1: T.add(b, snare(T.n(0.5)), 0.55, 0.05)
        T.add(b + 0.5, hat(T.n(0.2)), 0.18, 0.35)
        T.add(b, hat(T.n(0.1), 0.012), 0.1, 0.35)
    T.add(31.5, snare(T.n(0.4)), 0.4); T.add(31.75, snare(T.n(0.3)), 0.45)
    # brassy lead riff (two-bar phrase, answered)
    riff = [(0, 62, .5), (0.5, 65, .5), (1, 69, 1), (2, 68, .5), (2.5, 69, .5), (3, 72, .75),
            (4, 74, .5), (4.5, 72, .5), (5, 69, .5), (5.5, 68, .5), (6, 67, 1.5)]
    for phrase, shift in ((0, 0), (8, 0), (16, 5), (24, 0)):
        for off, m, d in riff:
            if phrase == 24 and off >= 4:
                m = [74, 76, 77, 81, 74][int((off - 4) * 2) % 5]
            n = T.n(d + 0.3)
            sig = (additive(hz(m + shift), n, 12, 1.1) + additive(hz(m + shift), n, 12, 1.1, 0.004)) * 0.5
            vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * np.arange(n) / SR)
            T.add(phrase + off, sig * vib * env(n, 0.02, 0.4, 0.6, 0.06, d * T.beat), 0.32, -0.2)
    # stabs on the "and" of 4 for comedic punch
    for bar in range(8):
        n = T.n(0.3)
        chord = sum(additive(hz(m), n, 8, 1.2) for m in (62, 65, 69)) / 3
        T.add(bar * 4 + 3.5, chord * env(n, 0.002, 0.08), 0.3, 0.3)
    T.render('chase_loop', 0.8)

# ---------- Alarm: two-tone cartoon siren, seamless 2 s loop ----------
def alarm():
    n = SR * 2
    t = np.arange(n) / SR
    f = np.where((t % 1.0) < 0.5, 880, 660).astype(float)
    k = int(0.01 * SR)
    f = np.convolve(np.concatenate([f[-k:], f, f[:k]]), np.ones(k) / k, 'same')[k:-k]
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = 0.6 * np.sign(np.sin(ph)) * 0.3 + 0.7 * np.sin(ph) + 0.2 * np.sin(2 * ph)
    y *= 0.85 + 0.15 * np.sin(2 * np.pi * 8 * t)
    save('alarm_loop', y / np.max(np.abs(y)) * 0.6)

stealth(); chase(); alarm()
