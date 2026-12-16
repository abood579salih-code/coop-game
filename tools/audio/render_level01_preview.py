#!/usr/bin/env python3
"""Offline preview mixer for the Level 1 sound design (numpy + ffmpeg, no game needed).

Mixes the REAL project assets the way the game does, with static positions, so a person can listen to a room or to the
music ladder without opening Godot:

  room clips   room beds (audio_rooms.json gains on top of each bed's own event dB, Ambience bus -8 dB), spot emitters
               (audio_emitters.json, inverse-distance gain from the room centre, equal-power pan), the Ambience-bus
               low-pass of the room, a walking footstep loop on the room's surface through a Schroeder reverb built from
               the room's reverb params (the SFX-bus reverb), and the stealth stems (base + a little near) as a bed at
               -12 dB through the calm 8 kHz Music low-pass.
  heist arc    60 s music ladder: base -> near -> suspicion -> spotted -> lockdown (Collector sting, chase handover on the
               next beat) -> victory. Uses the thresholds and fades from game/audio/audio_music_layers.gd / audio_music.gd.
  vault lift   bonus 40 s clip of the new rungs: vault-door drop, lift, half-second muffled quiet, ost_collapse (+3% in
               the last 10 s), siren.

Each clip is loudness-normalised to about -16 LUFS (ffmpeg ebur128), soft-limited under -2.5 dBFS (so the encoded file stays under -1 dBFS) and written as Ogg
Vorbis. Run:  python3 tools/audio/render_level01_preview.py [--out /mnt/project-files/music/level_01/] [name ...]
Needs: numpy, ffmpeg (libvorbis).
"""
import argparse
import json
import math
import os
import re
import subprocess
import sys

import numpy as np

SR = 44100
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
GAME = os.path.join(ROOT, "game")
AUDIO = os.path.join(GAME, "assets", "audio")
LEVEL = os.path.join(GAME, "levels", "level_01")
AMBIENCE_BUS_DB = -8.0   # AudioBuses: Ambience bus
MUSIC_BED_DB = -12.0     # the room clips: stealth stems as a bed
TARGET_LUFS = -16.0
CEILING = 10 ** (-2.5 / 20)  # -2.5 dBFS (leaves room for the Vorbis encoder overshoot)

ROOMS = ["atrium", "gallery", "vault", "street", "dock", "lobby"]
# AudioEvents (the bits the mixer needs): bed id -> (file, event dB)
BEDS = {
    "museum": ("ambience/museum_room_tone.ogg", 0.0), "city": ("ambience/city_night.ogg", -8.0),
    "hvac": ("ambience/museum_hvac.ogg", -2.0), "vault": ("ambience/vault_hum.ogg", 0.0),
    "rain": ("level01/rain_loop.ogg", -10.0), "wind": ("level01/wind_loop.ogg", -12.0)}
SPOTS = {  # event -> (file, db, range)
    "spot_hvac": ("ambience/museum_hvac.ogg", -4.0, 11.0), "spot_clock": ("level01/clock_tick.ogg", -6.0, 8.0),
    "spot_neon": ("level01/neon_buzz.ogg", -8.0, 14.0), "spot_rain": ("level01/rain_loop.ogg", -8.0, 22.0),
    "spot_drip": ("level01/drip_loop.ogg", -6.0, 9.0), "spot_wind": ("level01/wind_loop.ogg", -8.0, 28.0),
    "spot_freezer": ("level01/freezer_hum.ogg", -6.0, 9.0), "spot_case": ("level01/case_hum.ogg", -10.0, 6.0),
    "spot_machinery": ("level01/dock_machinery.ogg", -4.0, 16.0)}
SURFACE_FILES = {"concrete": ["footsteps/walk_concrete_0%d.ogg" % i for i in (1, 2, 3)],
                 "metal": ["footsteps/walk_metal_0%d.ogg" % i for i in (1, 2, 3)],
                 "wood": ["footsteps/walk_wood_0%d.ogg" % i for i in (1, 2, 3)],
                 "soft": ["footsteps/step_soft_0%d.ogg" % i for i in range(5)]}
STEMS = {k: "music/ost/ost_stealth_museum__%s.ogg" % k for k in ("base", "near", "suspicion", "spotted")}
STEM_TRIM_DB = {"base": 0.0, "near": -4.0, "suspicion": -4.0, "spotted": -3.0}  # AudioMusicLayers.GAIN_DB
BEAT_S = 60.0 / 108.0

_cache = {}


def db(x):
    return 10 ** (x / 20.0)


def load(rel):
    """Decode a project audio file to float32 stereo at SR."""
    if rel in _cache:
        return _cache[rel]
    path = os.path.join(AUDIO, rel)
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                       capture_output=True, check=True)
    a = np.frombuffer(r.stdout, dtype="<f4").reshape(-1, 2).copy()
    _cache[rel] = a
    return a


def loop_to(sig, n, start=0):
    reps = int(math.ceil((n + start) / len(sig))) + 1
    return np.tile(sig, (reps, 1))[start:start + n]


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def lowpass(sig, fc, order=2):
    """Zero-phase FFT low-pass with a Butterworth-like magnitude (order = 2 or 4)."""
    if fc >= SR / 2 - 100:
        return sig
    n = len(sig)
    size = 1 << (n - 1).bit_length()
    f = np.fft.rfftfreq(size, 1.0 / SR)
    h = 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))
    out = np.fft.irfft(np.fft.rfft(sig, size, axis=0) * h[:, None], size, axis=0)[:n]
    return out.astype(np.float32)


def resample_speed(sig, speed):
    """Plays `sig` at `speed` (pitch and tempo move together, like AudioStreamPlayer.pitch_scale)."""
    n = int((len(sig) - 1) / speed)
    x = np.arange(n) * speed
    i = x.astype(np.int64)
    fr = (x - i)[:, None].astype(np.float32)
    return sig[i] * (1 - fr) + sig[np.minimum(i + 1, len(sig) - 1)] * fr


def slew(target, up_s, down_s, rate=1000):
    """Follows `target` (array at `rate` Hz) like move_toward with separate up / down times (what the game's layers do)."""
    out = np.zeros_like(target)
    cur = 0.0
    for i, t in enumerate(target):
        step = 1.0 / ((up_s if t > cur else down_s) * rate)
        cur = min(cur + step, t) if t > cur else max(cur - step, t)
        out[i] = cur
    return out


def to_audio_rate(env, rate, n):
    return np.interp(np.arange(n) / SR, np.arange(len(env)) / rate, env).astype(np.float32)


# --- reverb -------------------------------------------------------------------------------------------------------

def _comb_ir(delay, g, n):
    """Impulse response of y[n] = x[n] + g*y[n-delay] (a sparse train)."""
    y = np.zeros(n)
    k = np.arange(0, n // delay)
    y[k * delay] = g ** k
    return y


def _allpass(x, delay, g):
    """Schroeder all-pass y[n] = -g*x[n] + x[n-D] + g*y[n-D], done a block of D samples at a time."""
    y = np.zeros_like(x)
    for s in range(0, len(x), delay):
        e = min(s + delay, len(x))
        xd = x[s - delay:e - delay] if s >= delay else np.zeros(e - s)
        yd = y[s - delay:e - delay] if s >= delay else np.zeros(e - s)
        y[s:e] = -g * x[s:e] + xd + g * yd
    return y


def schroeder_ir(room_size, damping, seed=1):
    """Stereo impulse response: six parallel feedback combs into four series all-passes (Schroeder / Freeverb layout).
    room_size sets the delay lengths and the RT60 (0.12 -> about 0.5 s, 0.9 -> about 3.6 s); damping closes a low-pass on
    the tail (0.25 bright, 0.9 dull)."""
    rt60 = 0.35 + 3.6 * room_size ** 1.4
    n = int(SR * rt60 * 1.1) + 4096
    scale = 0.55 + room_size
    base = [1116, 1188, 1277, 1356, 1422, 1491]
    out = []
    for ch in range(2):
        acc = np.zeros(n)
        for b in base:
            d = int(b * scale) + ch * 23
            g = 10 ** (-3.0 * d / (SR * rt60))
            acc += _comb_ir(d, g, n)
        acc /= len(base)
        for d, g in ((556, 0.5), (441, 0.5), (341, 0.6), (225, 0.6)):
            acc = _allpass(acc, d + ch * 11, g)
        out.append(acc)
    ir = np.stack(out, axis=1).astype(np.float32)
    ir = lowpass(ir, 14000.0 * (1.0 - 0.85 * damping), 2)
    ir /= np.sqrt((ir ** 2).sum(axis=0).mean()) + 1e-9  # unit energy
    return ir


def convolve(sig, ir):
    n = len(sig) + len(ir)
    size = 1 << (n - 1).bit_length()
    sf = np.fft.rfft(sig, size, axis=0)
    hf = np.fft.rfft(ir, size, axis=0)
    out = np.fft.irfft(sf * hf, size, axis=0)[:len(sig)]
    return out.astype(np.float32)


def reverb(sig, params):
    ir = schroeder_ir(params["room_size"], params["damping"])
    wet = convolve(sig, ir)
    return sig + wet * (params["wet"] * 2.5)  # dry stays 1.0, like the SFX bus reverb


# --- level data ---------------------------------------------------------------------------------------------------

def load_level():
    rooms = json.load(open(os.path.join(LEVEL, "audio_rooms.json")))
    emit = json.load(open(os.path.join(LEVEL, "audio_emitters.json")))
    level = json.load(open(os.path.join(LEVEL, "level_01.json")))
    floors = level.get("units", {}).get("floors", {"ground": 0.0, "upper": 6.0, "roof": 12.0})
    rects = {}
    for r in level["rooms"]:
        c0, r0, c1, r1 = r["rect"]
        rects[r["id"]] = (2.0 * c0, 2.0 * r0, 2.0 * (c1 + 1), 2.0 * (r1 + 1), float(floors.get(r["floor"], 0.0)))
    return rooms, emit["emitters"], rects


def listener_of(rect):
    x0, z0, x1, z1, y = rect
    return np.array([(x0 + x1) / 2, y + 1.6, (z0 + z1) / 2])


# --- mixing -------------------------------------------------------------------------------------------------------

def music_bed(n, rng):
    """Stealth stems as a calm bed: base full, near at half weight, through the calm 8 kHz Music low-pass."""
    mix = np.zeros((n, 2), np.float32)
    for k, w in (("base", 1.0), ("near", 0.5)):
        mix += loop_to(load(STEMS[k]), n) * db(STEM_TRIM_DB[k]) * w
    return lowpass(mix, 8000.0, 2) * db(MUSIC_BED_DB)


def footsteps(n, surface, rng, pace_hz=1.9):
    """Walking footsteps on `surface`: alternating files, small pitch / level jitter, about 1.9 steps per second."""
    out = np.zeros((n, 2), np.float32)
    files = [load(f) for f in SURFACE_FILES[surface]]
    t = 0.6
    i = 0
    while t < n / SR - 0.5:
        s = files[rng.integers(len(files))]
        s = resample_speed(s, float(rng.uniform(0.96, 1.05)))
        s = s * db(-5.0 + float(rng.uniform(-1.5, 1.0)))
        a = int(t * SR)
        out[a:a + len(s)] += s[:n - a]
        t += (1.0 / pace_hz) * float(rng.uniform(0.96, 1.04))
        i += 1
    return out


def room_mix(room, dur, rooms, emitters, rects, rng):
    n = int(dur * SR)
    prof = rooms["rooms"].get(room, rooms["default"])
    rect = rects[room]
    ear = listener_of(rect)
    amb = np.zeros((n, 2), np.float32)
    notes = []
    for bed, off in prof["beds"].items():
        if off <= -50:
            continue
        rel, edb = BEDS[bed]
        amb += loop_to(load(rel), n, int(rng.integers(0, 100000))) * db(edb + off)
        notes.append("%s %+.0f" % (bed, off))
    heard = []
    for e in emitters:
        if e["room"] != room:
            continue
        rel, edb, rng_m = SPOTS[e["event"]]
        rng_m = float(e.get("max_distance", rng_m))
        unit = float(e.get("unit_size", rng_m / 16.0))
        pos = np.array(e["pos"])
        d = float(np.linalg.norm(pos - ear))
        if d >= rng_m:
            continue
        g = min(1.0, unit / max(d, 1e-3)) * db(edb + float(e.get("db", 0.0)))
        pan = float(np.clip((pos[0] - ear[0]) / max(d, 1e-3), -1, 1))
        l, r = math.cos((pan + 1) * math.pi / 4), math.sin((pan + 1) * math.pi / 4)
        mono = loop_to(load(rel), n, int(rng.integers(0, 100000))).mean(axis=1)
        amb += np.stack([mono * g * l * math.sqrt(2), mono * g * r * math.sqrt(2)], axis=1)
        heard.append("%s %.1fm" % (e["id"], d))
    amb = lowpass(amb * db(AMBIENCE_BUS_DB), float(prof["ambience_lowpass_hz"]), 2)
    steps = reverb(footsteps(n, prof["surface"], rng), prof["reverb"])
    music = music_bed(n, rng)
    mix = amb + steps + music
    info = {"room": room, "surface": prof["surface"], "reverb": prof["reverb"], "lowpass_hz": prof["ambience_lowpass_hz"],
            "beds": notes, "spots_in_range": heard}
    return mix, info


class Arc:
    """Per-sample 'envelope' helper for the ladder clips: control rate 1 kHz."""
    RATE = 1000

    def __init__(self, dur):
        self.dur = dur
        self.n = int(dur * SR)
        self.m = int(dur * self.RATE)
        self.t = np.arange(self.m) / self.RATE

    def aud(self, env):
        return to_audio_rate(env, self.RATE, self.n)[:, None]


def stem_player(rel, n, start_s=0.0):
    """A looping stem, starting at `start_s` (so a loop begins on bar one when the clip says so)."""
    sig = load(rel)
    out = np.zeros((n, 2), np.float32)
    a = int(start_s * SR)
    out[a:] = loop_to(sig, n - a)
    return out


def oneshot(rel, n, start_s, speed=1.0):
    sig = load(rel)
    if speed != 1.0:
        sig = resample_speed(sig, speed)
    out = np.zeros((n, 2), np.float32)
    a = int(start_s * SR)
    seg = sig[:max(0, n - a)]
    out[a:a + len(seg)] = seg
    return out


def heist_arc(rng):
    A = Arc(60.0)
    t = A.t
    # Story: guard walks into range 5..10 s (20 m -> 6 m), INVESTIGATE 10..17, CHASE 17..25 (no lockdown), lockdown at 25
    # (Collector sting, chase on the next stealth beat), chase to 46, lift / win at 46.
    LOCK, WIN = 25.0, 46.0
    dist = np.interp(t, [0, 5, 10, 25], [30, 30, 6, 6])
    near_t = 1.0 - smoothstep(8.0, 14.0, dist)
    susp_t = ((t >= 10) & (t < 25)).astype(float)
    chase_in = (t >= 17) & (t < LOCK)
    swell = (t >= 17) & (t < 21)
    spot_t = np.where(chase_in, np.where(swell, 1.0, 0.35), 0.0)
    w = {"base": np.ones(A.m), "near": slew(near_t, 0.8, 1.5), "suspicion": slew(susp_t, 0.8, 1.5), "spotted": slew(spot_t, 0.8, 1.5)}
    # stealth hands over at the next beat after lockdown: fades out over 1.2 s; chase fades in over 0.5 s
    into = LOCK % (17.778)  # stems loop at 17.778 s
    delay = BEAT_S - (into % BEAT_S)
    chase_start = LOCK + delay
    stealth_gain = np.clip(1.0 - (t - LOCK) / 1.2, 0, 1)
    stealth_gain = np.where(t >= WIN, 0.0, stealth_gain)
    chase_gain = np.sqrt(np.clip((t - chase_start) / 0.5, 0, 1)) * np.clip(1.0 - (t - WIN) / 0.6, 0, 1)
    n = A.n
    stealth = np.zeros((n, 2), np.float32)
    for k in w:
        # equal-power fade like AudioMusic (sqrt of weight) is applied to the whole stealth player only
        stealth += stem_player(STEMS[k], n) * A.aud(w[k]) * db(STEM_TRIM_DB[k])
    stealth *= A.aud(np.sqrt(stealth_gain))
    chase = stem_player("music/ost/ost_chase.ogg", n, chase_start) * A.aud(chase_gain)
    # Collector sting at lockdown, music ducks 6 dB for 4 s, then releases at 6 dB / s
    duck = np.where((t >= LOCK) & (t < LOCK + 4.0), -6.0, np.where((t >= LOCK + 4.0) & (t < LOCK + 5.0), -6.0 + 6.0 * (t - LOCK - 4.0), 0.0))
    music = (stealth + chase) * A.aud(10 ** (duck / 20.0))
    sting = oneshot("music/ost/ost_stinger_collector.ogg", n, LOCK)
    victory = oneshot("music/ost/ost_victory.ogg", n, WIN + 0.6 + 0.25)  # 0.6 s fade, quarter-second silence, then Case Closed
    music = lowpass(music, 8000.0, 2)
    amb = loop_to(load("ambience/museum_room_tone.ogg"), n, 4000) * db(-22.0)
    amb *= A.aud(np.clip(1.0 - np.clip((t - LOCK) / 2.0, 0, 1) * 0.8, 0.2, 1.0))
    mix = music * db(-6.0) + sting * db(-4.0) + victory * db(-6.0) + amb
    marks = [(0, "base only (calm)"), (5, "guard approaches: near fades in"), (10, "INVESTIGATE: suspicion layer"),
             (17, "CHASE, alarm 1: spotted swell 4 s, then a low bed"), (LOCK, "alarm 2: Collector sting, music ducks, chase on the next beat"),
             (WIN, "WON: music out in 0.6 s, a quarter second of silence, ost_victory")]
    return mix, {"timeline": marks}


def vault_lift(rng):
    A = Arc(40.0)
    t = A.t
    n = A.n
    OPEN, LIFT = 4.0, 14.0
    # vault drop curve, same numbers as AudioMusic.vault_drop_db
    down, hold, back, rise, floor_db, creep = 0.4, 5.0, 2.0, 4.0, -40.0, -6.0

    def ss(a, b, x):
        return smoothstep(a, b, x)
    u = t - OPEN
    drop = np.zeros_like(t)
    drop = np.where((u >= 0) & (u < down), floor_db * ss(0, down, u), drop)
    drop = np.where((u >= down) & (u < down + hold), floor_db, drop)
    v = u - down - hold
    drop = np.where((v >= 0) & (v < back), floor_db + (creep - floor_db) * ss(0, back, v), drop)
    v2 = v - back
    drop = np.where((v2 >= 0) & (v2 < rise), creep * (1 - ss(0, rise, v2)), drop)
    drop = np.where(t >= LIFT, 0.0, drop)  # the lift cancels the drop (the stealth stems fade out anyway)
    mute = np.clip(-drop / 40.0, 0, 1)
    nstem = np.where(t > 2, 0.6, 0.0)  # a guard strolls by in range
    w = {"base": np.ones(A.m), "near": slew(nstem, 0.8, 1.5)}
    stealth = np.zeros((n, 2), np.float32)
    for k in w:
        stealth += stem_player(STEMS[k], n) * A.aud(w[k]) * db(STEM_TRIM_DB[k])
    stealth_gain = np.clip(1.0 - (t - LIFT) / 1.2, 0, 1)
    stealth *= A.aud(db(drop) * np.sqrt(stealth_gain))
    open_ = lowpass(stealth, 8000.0, 2)
    muffled = lowpass(stealth, 600.0, 4)
    m = A.aud(mute)
    stealth = open_ * (1 - m) + muffled * m
    # the lift's quiet: 0.5 s muffled, then ost_collapse from bar one, 3% faster for the last 10 s
    cstart = LIFT + 0.5
    sig = load("music/ost/ost_collapse.ogg")
    cn = n - int(cstart * SR)
    normal = loop_to(sig, int((cn / SR - 10.0) * SR))
    fast_src = loop_to(sig, int(10.0 * SR * 1.03) + 10, len(normal) % len(sig))
    fast = resample_speed(fast_src, 1.03)[:int(10.0 * SR)]
    coll = np.zeros((n, 2), np.float32)
    seg = np.concatenate([normal, fast])[:cn]
    coll[int(cstart * SR):int(cstart * SR) + len(seg)] = seg
    coll *= A.aud(np.sqrt(np.clip((t - cstart) / 0.5, 0, 1)) * np.clip((A.dur - t) / 1.5, 0, 1))
    # during the half second after the lift the music bus is closed to 800 Hz
    q0, q1 = int(LIFT * SR), int(cstart * SR)
    stealth[q0:q1] = lowpass(stealth[q0:q1], 800.0, 2)
    music = lowpass(stealth + coll, 8000.0, 2)
    door = oneshot("gadgets/vault_open.ogg", n, OPEN) * db(2.0)
    hum = loop_to(load("ambience/vault_hum.ogg"), n, 500) * db(-14.0) * A.aud(np.clip((t - OPEN) / 2.0, 0, 1) * 0.8 + 0.2)
    siren = loop_to(load("alarms/alarm_loop.ogg"), n) * db(-18.0) * A.aud(np.clip((t - LIFT) / 0.3, 0, 1))
    mix = music * db(-6.0) + door * db(-6.0) + hum + siren * 1.0
    marks = [(0, "stealth: base, near fades in"), (OPEN, "vault opens: stems fall to near silence behind a 600 Hz low-pass (0.4 s)"),
             (OPEN + down, "hush held 5 s, vault hum comes up"), (OPEN + down + hold, "stems creep back at -6 dB, then rise"),
             (LIFT, "prize lifted: stealth out in 1.2 s, 0.5 s muffled quiet"), (cstart, "ost_collapse starts from bar one, siren"),
             (A.dur - 10.0, "collapse 3% faster (last 10 s of the clock)")]
    return mix, {"timeline": marks}


# --- finishing ----------------------------------------------------------------------------------------------------

def write_wav(path, a):
    pcm = (np.clip(a, -1, 1) * 32767).astype("<i2")
    import wave
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def lufs(path):
    r = subprocess.run(["ffmpeg", "-nostats", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True)
    m = re.findall(r"I:\s+(-?[\d.]+) LUFS", r.stderr)
    return float(m[-1]) if m else float("nan")


def softlimit(a, ceiling=CEILING):
    """Gentle tanh knee above 0.7 of the ceiling, so nothing crosses -1 dBFS."""
    k = 0.7 * ceiling
    mag = np.abs(a)
    over = mag > k
    out = a.copy()
    out[over] = np.sign(a[over]) * (k + (ceiling - k) * np.tanh((mag[over] - k) / (ceiling - k)))
    return out


def finish(mix, out_path, fade_in=0.05, fade_out=0.6):
    n = len(mix)
    mix = mix.astype(np.float32).copy()
    fi, fo = int(fade_in * SR), int(fade_out * SR)
    mix[:fi] *= np.linspace(0, 1, fi)[:, None]
    mix[-fo:] *= np.linspace(1, 0, fo)[:, None]
    tmp = out_path + ".tmp.wav"
    write_wav(tmp, mix / max(1.0, float(np.abs(mix).max())))
    cur = lufs(tmp)
    g = db(TARGET_LUFS - cur)
    mix = softlimit(mix / max(1.0, float(np.abs(mix).max())) * g)
    write_wav(tmp, mix)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", out_path], check=True)
    os.remove(tmp)
    return lufs(out_path)


def volumedetect(path):
    r = subprocess.run(["ffmpeg", "-nostats", "-i", path, "-af", "volumedetect", "-f", "null", "-"], capture_output=True, text=True)
    mx = re.search(r"max_volume: (-?[\d.]+) dB", r.stderr)
    mean = re.search(r"mean_volume: (-?[\d.]+) dB", r.stderr)
    return float(mx.group(1)), float(mean.group(1))


def duration(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path], capture_output=True, text=True)
    return float(r.stdout.strip())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="/mnt/project-files/music/level_01/")
    ap.add_argument("--room-seconds", type=float, default=40.0)
    ap.add_argument("names", nargs="*", help="clip names to render (default: all)")
    args = ap.parse_args()
    out = args.out if args.out.endswith("/") else args.out + "/"
    os.makedirs(out, exist_ok=True)
    rooms, emitters, rects = load_level()
    clips = {}
    for i, r in enumerate(ROOMS):
        clips["room_%s" % r] = (lambda r=r, i=i: room_mix(r, args.room_seconds, rooms, emitters, rects, np.random.default_rng(100 + i)))
    clips["heist_arc"] = lambda: heist_arc(None)
    clips["vault_lift"] = lambda: vault_lift(None)
    todo = args.names or list(clips)
    report = {}
    for name in todo:
        mix, info = clips[name]()
        path = out + name + ".ogg"
        got = finish(mix, path)
        mx, mean = volumedetect(path)
        report[name] = {"seconds": round(duration(path), 2), "lufs": round(got, 1), "max_volume_db": mx, "mean_volume_db": mean, **info}
        print("%-12s %5.1fs  %6.1f LUFS  max %6.1f dB  mean %6.1f dB" % (name, report[name]["seconds"], got, mx, mean))
    json.dump(report, open(out + "render_report.json", "w"), indent=1, default=str)


if __name__ == "__main__":
    sys.exit(main())
