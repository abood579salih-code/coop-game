"""Generate a mesh-free animation GLB from the crew's exact glTF skeleton."""
import json
import struct
from pathlib import Path
from math import sin, cos, pi, atan2, acos, sqrt, radians
from mathutils import Quaternion, Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "game/assets/models/crew/showoff.glb"
OUTPUT = ROOT / "game/assets/models/hero/hero_anims.glb"
raw = SOURCE.read_bytes()
size = struct.unpack_from("<I", raw, 12)[0]
source = json.loads(raw[20:20+size])
nodes = source["nodes"]
keep = [i for i, n in enumerate(nodes) if "mesh" not in n and n.get("name") != "Node_1"]
mapping = {old: new for new, old in enumerate(keep)}
nodes = [dict(nodes[i]) for i in keep]
for n in nodes:
    if "children" in n:
        n["children"] = [mapping[i] for i in n["children"] if i in mapping]
        if not n["children"]:
            del n["children"]
names = {n["name"]: i for i, n in enumerate(nodes)}
parents = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
rest = {}
positions = {}

def quat(n):
    x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    return Quaternion((w, x, y, z)).normalized()

def visit(i, q, p):
    n = nodes[i]
    rest[i] = q @ quat(n)
    positions[i] = p + q @ Vector(n.get("translation", [0, 0, 0]))
    for child in n.get("children", []):
        visit(child, rest[i], positions[i])

root = names["CrewRig"]
visit(root, Quaternion(), Vector((0, 0, 0)))
assert len(rest) == len(nodes)
hips = names["Hips"]
def rotation(axis, angle):
    return Quaternion(Vector(axis), radians(angle))

def rx(a):
    return rotation((1, 0, 0), a)

def rz(a):
    return rotation((0, 0, 1), a)

def clamp(x):
    return max(-1.0, min(1.0, x))

def smooth(t):
    return t*t*(3-2*t)

blob = bytearray()
views, accessors, animations = [], [], []

def accessor(values, kind, width, bounds=False):
    while len(blob) % 4:
        blob.append(0)
    offset = len(blob)
    for value in values:
        blob.extend(struct.pack("<" + "f"*width, *(value if width > 1 else [value])))
    views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(blob)-offset})
    a = {"bufferView": len(views)-1, "componentType": 5126, "count": len(values), "type": kind}
    if bounds:
        a.update(min=[min(values)], max=[max(values)])
    accessors.append(a)
    return len(accessors)-1

def solve_run(side, frame, hip_drop):
    upper, lower, a0, b0, ankle_y = legs[side]
    phase = (frame + (0 if side == "Right" else 6)) % 12
    # Contact samples 0..3 move exactly 0.2 m/frame in the rearward direction.
    if phase <= 3:
        z, lift = -.3 + .2*phase, 0
    else:
        t = (phase-3)/9
        z = .3 - .6*smooth(t)
        lift = .20*sin(pi*t)**2
    hip_y = positions[hips].y - hip_drop
    down = hip_y - ankle_y - lift
    distance = sqrt(down*down + z*z)
    assert abs(upper-lower) < distance < upper+lower, (side, frame, distance, upper+lower)
    direction = atan2(z, down)
    bend = acos(clamp((upper*upper + distance*distance - lower*lower)/(2*upper*distance)))
    upper_angle = direction - bend
    lower_angle = atan2(z-upper*sin(upper_angle), down-upper*cos(upper_angle))
    # These are absolute world-space deltas from the source rest pose.
    return rx((a0-upper_angle)*180/pi), rx((b0-lower_angle)*180/pi)

base = {
    "idle": (72, True), "run": (12, True), "sneak": (36, True),
    "jump": (24, False), "fall": (30, True), "land": (18, False),
    "carry_heavy_together": (48, True), "high_five": (24, False),
    "caught": (24, False), "holding_cell": (60, True),
    "victory": (48, True), "busted": (48, False),
}
for hero in ("heavy", "showoff", "menace", "professional"):
    for clip in ("idle", "run", "victory"):
        base[clip + "_" + hero] = base[clip]

for name, (length, loop) in base.items():
    clip = name.split("_")[0]
    hero = next((h for h in ("heavy", "showoff", "menace", "professional")
                 if name.endswith("_"+h)), "")
    # Sample personal clips against the corresponding actor's rest transforms.
    data = SOURCE.with_name((hero or "showoff")+".glb").read_bytes()
    src = json.loads(data[20:20+struct.unpack_from("<I", data, 12)[0]])
    by_name = {n["name"]: n for n in src["nodes"] if "name" in n}
    for n in nodes:
        for field in ("translation","rotation"):
            n[field] = by_name[n["name"]].get(field, [0,0,0] if field=="translation" else [0,0,0,1])
    visit(root, Quaternion(), Vector((0,0,0)))
    legs = {}
    for side in ("Right", "Left"):
        a, b, c = (positions[names[side + part]] for part in ("UpperLeg", "LowerLeg", "Foot"))
        legs[side] = ((b-a).length, (c-b).length,
                      atan2((b-a).z, -(b-a).y), atan2((c-b).z, -(c-b).y), c.y)
    channels, samplers = [], []
    samples = {i: [] for i in range(len(nodes)) if i != root}
    translations = []
    last = {}
    for f in range(length+1):
        t = f/length
        wave = sin(2*pi*t)
        pulse = sin(pi*t)**2
        delta = {}
        drop = 0
        def setrot(bone, q):
            delta[names[bone]] = q
        setrot("Spine", rx(0))
        if clip == "run":
            drop = .15  # Constant hip height prevents importer key reduction from shifting stance.
            setrot("Spine", rx(12 if hero != "heavy" else 17))
            setrot("Head", rx(-8 + (5 if hero == "menace" else 0)))
            for side, sign in (("Right", 1), ("Left", -1)):
                phase = 2*pi*(f + (0 if sign == 1 else 6))/12
                up, low = solve_run(side, f, drop)
                delta[names[side+"UpperLeg"]] = up
                delta[names[side+"LowerLeg"]] = low
                delta[names[side+"Foot"]] = Quaternion()
                swing = {"heavy": 34, "showoff": 48, "menace": 37,
                         "professional": 39}.get(hero, 42)
                setrot(side+"UpperArm", rx(swing*cos(phase)) @ rz(sign*8))
                setrot(side+"LowerArm", rx(-65))
        else:
            crouch = {"sneak": 24, "land": 35*pulse, "jump": 20*pulse,
                      "fall": 10, "busted": 35*smooth(max(0, (t-.3)/.7)), "carry": 10}.get(clip, 0)
            if clip == "sneak":
                drop = .11
            elif clip == "land":
                drop = .13*pulse
            elif clip == "busted":
                drop = .10*smooth(max(0, (t-.3)/.7))
            setrot("Spine", rx(crouch*.6 + 2*wave))
            setrot("Head", rx(-crouch*.3 + 2*wave))
            if hero == "menace":
                setrot("Head", rx(8+2*wave))
            elif hero == "professional":
                setrot("Head", rz(3*wave))
            elif hero == "showoff":
                setrot("Chest", rz(5*wave))
            elif hero == "heavy":
                setrot("Chest", rx(5+2*wave))
            for side, sign in (("Right", 1), ("Left", -1)):
                stride = 8*wave*sign if clip == "sneak" else 0
                setrot(side+"UpperLeg", rx(-crouch-stride))
                setrot(side+"LowerLeg", rx(2*crouch))
                setrot(side+"Foot", rx(-crouch))
                arm, bend, spread = 0, 8, 9
                if clip == "carry":
                    arm, bend, spread = -55, -42, -12
                elif clip == "high":
                    if sign == 1:
                        arm, bend, spread = -25*pulse, 12, 9+125*pulse
                elif clip == "caught":
                    arm, bend, spread = -25*t, 12, 9+125*t
                elif clip == "holding":
                    arm, bend, spread = -30+2*wave, -35, 8
                elif clip == "victory":
                    arm, bend, spread = -15*pulse, 12, 9+105*pulse
                    if hero == "showoff" and sign == 1:
                        spread += 25*pulse
                    elif hero == "heavy":
                        spread -= 20*pulse
                    elif hero == "menace":
                        arm -= 25*pulse
                    elif hero == "professional":
                        spread -= sign*20*pulse
                elif clip == "jump":
                    arm, bend, spread = 15*pulse, 20, 9+35*pulse
                elif clip == "fall":
                    arm, bend, spread = 10, 18, 48+5*wave
                elif clip == "busted":
                    arm, bend, spread = 0, 8, 9
                elif clip == "sneak":
                    arm, bend = -sign*10*wave, -32
                setrot(side+"UpperArm", rx(arm) @ rz(sign*spread))
                setrot(side+"LowerArm", rx(bend))
        # Apply local increments in the rest world basis. Run legs use absolute
        # world orientations so the ankle remains planted despite parent motion.
        posed = {root: rest[root]}
        def pose(i):
            n = nodes[i]
            if i != root:
                parent = parents[i]
                d = delta.get(i, Quaternion())
                if not (clip == "run" and "Leg" in n["name"]):
                    d = Quaternion((d.w, -d.x, d.y, d.z))
                if clip == "run" and any(n["name"] == s+p for s in legs
                                         for p in ("UpperLeg", "LowerLeg", "Foot")):
                    world = d @ rest[i]
                else:
                    world = posed[parent] @ rest[parent].inverted() @ d @ rest[i]
                local = posed[parent].inverted() @ world
                local.normalize()
                if i in last and local.dot(last[i]) < 0:
                    local.negate()
                last[i] = local.copy()
                samples[i].append([local.x, local.y, local.z, local.w])
                posed[i] = world
            for child in n.get("children", []):
                pose(child)
        pose(root)
        p = list(nodes[hips].get("translation", [0, 0, 0]))
        p[1] -= drop
        translations.append(p)
    times = accessor([f/30 for f in range(length+1)], "SCALAR", 1, True)
    for i, values in samples.items():
        # Keep the original rest rotation for static joints without a channel.
        original = nodes[i].get("rotation", [0, 0, 0, 1])
        if all(abs(a-b)<1e-6 for v in values for a,b in zip(v, original)):
            continue
        out = accessor(values, "VEC4", 4)
        samplers.append({"input": times, "output": out, "interpolation": "LINEAR"})
        channels.append({"sampler": len(samplers)-1, "target": {"node": i, "path": "rotation"}})
    out = accessor(translations, "VEC3", 3)
    samplers.append({"input": times, "output": out, "interpolation": "LINEAR"})
    channels.append({"sampler": len(samplers)-1, "target": {"node": hips, "path": "translation"}})
    animations.append({"name": name, "channels": channels, "samplers": samplers,
                       "extras": {"loop": loop, "fps": 30}})

for n in nodes:
    original = source["nodes"][keep[names[n["name"]]]]
    for field in ("translation","rotation"):
        if field in original:
            n[field] = original[field]
        else:
            n.pop(field, None)
doc = {"asset": {"version": "2.0", "generator": "CAPERS hero animation pipeline"},
       "scene": 0, "scenes": [{"nodes": [root]}], "nodes": nodes,
       "animations": animations, "buffers": [{"byteLength": len(blob)}],
       "bufferViews": views, "accessors": accessors}
doc["skins"] = [{"joints":[mapping[i] for i in source["skins"][0]["joints"]]}]
js = json.dumps(doc, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
blob.extend(b"\0" * (-len(blob) % 4))
OUTPUT.parent.mkdir(parents=True, exist_ok=True)
OUTPUT.write_bytes(struct.pack("<4sII", b"glTF", 2, 12+8+len(js)+8+len(blob))
                   + struct.pack("<I4s", len(js), b"JSON") + js
                   + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
print("Generated", len(animations), "clips:", OUTPUT)

