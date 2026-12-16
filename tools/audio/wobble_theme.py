"""The Wobble: a wobbly, out-of-tune tuba sting for when the Big Guy suit starts to wobble (suspicion over 50).
Original CAPERS sound, synthesized from scratch with numpy (no samples, nothing external).
Usage: python3 tools/audio/wobble_theme.py   (writes game/assets/audio/stingers/wobble_tuba.ogg; needs ffmpeg to encode the .ogg)
Score: oom, oom, bwaaa (flat), then a long sagging bwooooomp that loses air. Every note is detuned on purpose, a second
voice beats against the first, and the vibrato widens as the "player" runs out of breath."""
import os, subprocess, numpy as np

SR = 44100
rng = np.random.default_rng(2026)
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "assets", "audio", "stingers", "wobble_tuba.ogg")
PEAK = 10 ** (-1.5 / 20)
LENGTH = 3.0


def T(dur):
    return np.arange(int(round(dur * SR))) / SR


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def cents(c):
    return 2 ** (np.asarray(c) / 1200.0)


def lowpass(x, cutoff):
    """One-pole-ish smoothing through an FFT brick with a soft knee (offline, so cost does not matter)."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X / (1 + (f / cutoff) ** 4), len(x))


def bandpass(x, lo, hi):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    m = 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 4) / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * m, len(x))


def tuba(midi, dur, detune, vib_from, vib_to, vib_hz, sag=0.0, bright=1.0, tremolo=0.0):
    """One brass note. `detune` cents (the wrong note on purpose), vibrato widening vib_from -> vib_to cents,
    `sag` cents of pitch lost over the note (the air running out), `tremolo` amplitude wobble depth."""
    t = T(dur)
    u = t / dur
    vib = (vib_from + (vib_to - vib_from) * u) * np.sin(2 * np.pi * vib_hz * t + rng.uniform(0, 6.28))
    f = hz(midi) * cents(detune - sag * u ** 1.6 + vib)
    # lip flutter at the start: the pitch scoops up from 60 cents flat in 40 ms
    f = f * cents(-60 * np.exp(-t / 0.035))
    ph = np.cumsum(f) / SR
    y = np.zeros_like(t)
    # tuba: strong low harmonics, a soft blat above; brightness rises with the attack and dies with the air
    bri = bright * (0.35 + 0.65 * np.minimum(t / 0.06, 1.0)) * (1.0 - 0.55 * u ** 1.5)
    for k in range(1, 15):
        amp = (1.0 / k ** 1.05) * np.exp(-k * (1.0 - bri) * 0.42)
        y += amp * np.sin(2 * np.pi * k * ph)
    # second voice, 17 cents sharp and a touch quieter: the beating is what sounds "out of tune"
    ph2 = np.cumsum(f * cents(17)) / SR
    for k in range(1, 8):
        y += 0.45 * (1.0 / k ** 1.1) * np.exp(-k * (1.0 - bri) * 0.42) * np.sin(2 * np.pi * k * ph2 + 0.7)
    # breath and lip buzz
    y += 0.10 * lowpass(rng.uniform(-1, 1, len(t)), 2200) * np.exp(-t / 0.05)
    y += 0.025 * bandpass(rng.uniform(-1, 1, len(t)), 150, 900) * (0.4 + 0.6 * u)
    amp_env = np.minimum(t / 0.025, 1.0) * np.clip((dur - t) / 0.07, 0, 1) * (1.0 - 0.35 * u)
    if tremolo:
        amp_env = amp_env * (1.0 - tremolo * 0.5 * (1 + np.sin(2 * np.pi * 6.3 * t)))
    return lowpass(y, 1800 + 2600 * bright) * amp_env


def place(buf, sig, start):
    i = int(round(start * SR))
    k = min(len(sig), len(buf) - i)
    if k > 0:
        buf[i:i + k] += sig[:k]


def build():
    buf = np.zeros(int(LENGTH * SR))
    # (start, midi, dur, detune cents, vibrato from, to, sag, tremolo)
    score = [
        (0.00, 55, 0.26, -34, 4, 8, 20, 0.0),    # G3, flat
        (0.33, 55, 0.26, +27, 4, 8, 15, 0.0),    # G3 again, sharp: nobody agrees on this note
        (0.66, 52, 0.50, -58, 10, 28, 45, 0.1),  # E3, very flat, starting to shake
        (1.22, 48, 1.55, -22, 14, 70, 210, 0.45),  # C3: the long one, sags nearly two semitones and shakes like a jelly
    ]
    for start, midi, dur, det, v0, v1, sag, trem in score:
        place(buf, tuba(midi, dur, det, v0, v1, 5.0 if midi > 50 else 4.6, sag, 1.0, trem), start)
    # a woodblock-ish thump under each note (the Big Guy's foot): short low sine drop
    for start in (0.0, 0.33, 0.66, 1.22):
        t = T(0.16)
        thump = np.sin(2 * np.pi * np.cumsum(90 * np.exp(-t / 0.05) + 42) / SR) * np.exp(-t / 0.06)
        place(buf, 0.5 * thump, start)
    # the air leaves: a soft pbbbbt of bandpassed noise with a falling centre, right after the last note
    t = T(0.45)
    nz = bandpass(rng.uniform(-1, 1, len(t)), 180, 1400) * np.exp(-t / 0.16) * np.minimum(t / 0.01, 1)
    nz *= 0.5 * (1 + 0.8 * np.sin(2 * np.pi * np.cumsum(30 - 18 * t / 0.45) / SR))
    place(buf, 0.22 * nz, 2.72 - 0.12)
    return buf


def finish(x):
    x = x - x.mean()
    x = x * (PEAK / np.max(np.abs(x)))
    n = int(0.004 * SR)
    x[:n] *= np.linspace(0, 1, n)
    m = int(0.05 * SR)
    x[-m:] *= np.linspace(1, 0, m)
    return x.astype(np.float32)


def encode(x):
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", "-ar", str(SR), OUT], input=x.tobytes(), check=True)


if __name__ == "__main__":
    sig = finish(build())
    encode(sig)
    print("wrote", OUT, "%.2f s" % (len(sig) / SR))
