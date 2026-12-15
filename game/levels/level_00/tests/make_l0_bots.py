#!/usr/bin/env python3
"""Writes the Orientation Day bot scripts (l0_*.json) and their --warps strings (l0_*.warps).
Run from this folder after changing the level layout: python3 make_l0_bots.py
Bot clock = seconds since the local player spawned. look_yaw: 0 = north (-Z), 90 = west, 180 = south, -90 = east."""
import json


def course():
    steps, warps = [], []

    def S(t, **k):
        steps.append(dict(t=round(t, 2), **k))

    def W(t, x, y, z):
        warps.append(f"{round(t, 2)}:{x},{y},{z}")

    S(0.3, look_yaw=90, move=[0, -1]); S(2.1, move=[0, 0])                 # walk 10 m
    W(2.5, 67, 0.5, 38.6); S(2.8, press=["interact"])                      # wedge the fire exit
    W(3.2, 46, 0.5, 40.5); S(3.5, press=["interact"])                      # past the barrier, boom button
    S(3.7, look_yaw=90, move=[0, -1], hold=["sprint"]); S(6.0, move=[0, 0], hold=[])  # sprint through
    W(6.3, 9, 0.5, 38.5); S(6.6, look_yaw=0, press=["quick_chat"])         # intercom
    W(7.2, 20, 0.5, 6)                                                     # Trust room (stealth step)
    t = 7.6
    for x in [23, 27]:                                                     # lever 1 = pie, lever 3 = live (--trust-live=2)
        W(t, x, 0.5, 4.4); S(t + 0.25, look_yaw=0, press=["interact"]); t += 1.6
    W(t, 37, 0.5, 6.6); S(t + 0.3, press=["interact"]); t += 0.8           # Shrink dispenser
    W(t, 45, 0.5, 6.6); S(t + 0.3, press=["interact"]); t += 0.8           # Stretch dispenser
    S(t, press=["power_1"]); W(t + 0.6, 39, 0.3, 13.0); t += 1.6           # shrink, into the vent
    S(t, press=["power_1"]); t += 0.8                                      # back to size
    W(t, 43, 0.5, 4.0); S(t + 0.3, look_yaw=180, press=["power_2"]); t += 1.2  # stretch the ceiling handle
    W(t, 29, 0.5, 21); S(t + 0.2, press=["quick_chat"]); S(t + 0.5, press=["quick_chat"])  # 2nd and 3rd line: "Need a hand!"
    S(t + 1.0, look_yaw=0, press=["high_five"]); t += 3.7                  # BUDDY (summoned) fires us at the buzzer
    S(t, press=["drop_power"]); S(t + 0.3, press=["drop_power"]); t += 0.8
    W(t, 53, 0.5, 6.6); S(t + 0.3, press=["interact"]); t += 0.8           # Doodle dispenser
    W(t, 58, 0.5, 3.0); S(t + 0.3, look_yaw=180, press=["power_1"]); t += 1.0  # donut on the easel
    W(t, 67, 0.5, 11.4); S(t + 0.3, press=["interact"]); t += 0.8          # Swap dispenser
    W(t, 60, 0.5, 5); S(t + 0.3, look_yaw=-90, press=["power_2"]); t += 1.0    # swap into the cage
    W(t, 69, 0.5, 3.2); S(t + 0.3, press=["interact"]); t += 0.8           # ART button
    W(t, 67, 0.5, 5); t += 7.0                                             # wait out the Swap cooldown (8 s)
    S(t, look_yaw=90, press=["power_2"]); t += 1.0                         # swap back out
    S(t, press=["drop_power"]); S(t + 0.3, press=["drop_power"]); t += 0.8
    W(t, 53, 0.5, 24.6); S(t + 0.3, press=["interact"]); t += 0.8          # Grow dispenser
    W(t, 53, 0.5, 29.4); S(t + 0.3, press=["interact"]); t += 0.8          # Phase dispenser
    S(t, press=["power_1"]); W(t + 0.5, 59.5, 0.5, 27); S(t + 1.5, press=["interact"]); t += 3.0  # grow, lift the shutter
    S(t, press=["interact"]); S(t + 0.3, press=["power_1"]); t += 1.5      # let go, back to size
    W(t, 60.5, 0.5, 27); S(t + 0.2, press=["power_2"]); S(t + 0.4, look_yaw=-90, move=[0, -1]); S(t + 1.6, move=[0, 0]); t += 2.5  # phase through
    W(t, 55, 6.5, 29.6); S(t + 0.4, look_yaw=0, press=["interact"]); t += 1.0  # take the Mug
    W(t, 67, 0.5, 40); t += 3.0                                            # car park (fire exit was wedged)
    return steps, warps, t


def main():
    steps, warps, end = course()
    json.dump({"steps": steps}, open("l0_course.json", "w"))
    open("l0_course.warps", "w").write(";".join(warps))
    json.dump({"steps": [{"t": 0.6, "press": ["interact"]}, {"t": 1.6, "look_yaw": 180, "press": ["power_1"]}]}, open("l0_doug.json", "w"))
    open("l0_doug.warps", "w").write("0.3:53,0.5,6.6;1.2:58,0.5,3.0;2.4:51,0.5,3.0")
    print(f"l0_course ends at {end:.1f} s")


main()
