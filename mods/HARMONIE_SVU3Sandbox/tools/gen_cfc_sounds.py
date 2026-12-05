#!/usr/bin/env python3
"""HARMONIE - Car for Crash 2.1: the crafting minigames' sounds.

Every sound is synthesized here from noise and sine waves (no recorded or
third-party audio). Same proven route as From Garden to Plate's cooking
sounds: short one-shots of category UI played with
getSoundManager():playUISound(); a sound that lasts while you work
(welding, grinding, brushing, spraying, bending) is one short grain played
again while the mouse is held, so it stops within a grain of letting go.
The game's per-sound volume does not reach UI sounds, so each sound exists
at several loudness levels (NAME_v25 .. NAME_v75, NAME = 100); the
minigame's volume setting picks the file.

Writes 16-bit mono 22.05 kHz WAVs to ../42/media/sound/, the sound script
../42/media/scripts/HARMONIE_CFC_Sounds.txt and the lengths table
../42/media/lua/client/HARMONIECFC/HCFC_MG_SoundLengths.lua.
Run with the system python (needs numpy): /usr/bin/python3 gen_cfc_sounds.py
"""
import os, wave
import numpy as np

SR = 22050
HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(HERE, "..", "42", "media")
SOUND_DIR = os.path.join(BASE, "sound")
SCRIPT = os.path.join(BASE, "scripts", "HARMONIE_CFC_Sounds.txt")
LENGTHS = os.path.join(BASE, "lua", "client", "HARMONIECFC", "HCFC_MG_SoundLengths.lua")
LEVELS = (25, 50, 75, 100)
rng = np.random.default_rng(21)
os.makedirs(SOUND_DIR, exist_ok=True)


def T(d): return np.arange(int(d * SR)) / SR
def noise(d): return rng.uniform(-1, 1, int(d * SR))


def lp(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x); p = 0.0
    for i, v in enumerate(x):
        p = (1 - a) * v + a * p; y[i] = p
    return y


def hp(x, c): return x - lp(x, c)
def bp(x, lo, hi): return lp(hp(x, lo), hi)
def env(n, tau): return np.exp(-np.arange(n) / SR / tau)


def fade(x, a=0.004, r=0.02):
    x = x.copy(); na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    x[:na] *= np.linspace(0, 1, na); x[-nr:] *= np.linspace(1, 0, nr); return x


def place(buf, s, at):
    i = int(at * SR); j = min(len(buf), i + len(s)); buf[i:j] += s[: j - i]


def norm(x, peak=0.8):
    m = np.max(np.abs(x)) or 1; return x / m * peak


def tone(f, d, tau, harm=(1,)):
    t = T(d); s = np.zeros(len(t))
    for k, a in enumerate(harm):
        s += a * np.sin(2 * np.pi * f * (k + 1) * t)
    return s * env(len(t), tau)


# ------------------------------------------------------------ grains (looped while held)
def weld():        # arc crackle + buzz
    d = 0.22; t = T(d)
    s = np.sign(np.sin(2 * np.pi * 120 * t)) * 0.12 + bp(noise(d), 1500, 6000) * 0.5
    for _ in range(14):
        place(s, hp(noise(0.004), 3000) * rng.uniform(0.4, 1.0), rng.uniform(0, d - 0.005))
    return fade(norm(s, 0.55), 0.02, 0.03)


def grind():       # wire wheel / grinder on steel
    d = 0.2; t = T(d)
    s = bp(noise(d), 2000, 7000) * (0.7 + 0.3 * np.sin(2 * np.pi * 40 * t)) + np.sin(2 * np.pi * 2900 * t) * 0.08
    return fade(norm(s, 0.45), 0.02, 0.03)


def brush():       # hand wire brush / sandpaper strokes
    d = 0.24; t = T(d)
    s = bp(noise(d), 1200, 5000) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 5 * t)))
    return fade(norm(s, 0.4), 0.03, 0.04)


def spray():       # paint / coating hiss
    d = 0.25
    s = hp(noise(d), 3500) * 0.8 + bp(noise(d), 800, 2500) * 0.2
    return fade(norm(s, 0.35), 0.04, 0.05)


def creak():       # steel bending
    d = 0.26; t = T(d)
    f = 180 + 60 * np.sin(2 * np.pi * 3 * t)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.4 * (1 + np.sign(np.sin(2 * np.pi * 23 * t)) * 0.3) + lp(noise(d), 600) * 0.4
    return fade(norm(s, 0.45), 0.03, 0.04)


def screw():       # screwdriver turning in a terminal
    d = 0.16; s = np.zeros(int(d * SR))
    for k in range(4):
        place(s, hp(noise(0.006), 2500) * env(int(0.006 * SR), 0.002), k * 0.038)
    return fade(norm(s, 0.4), 0.003, 0.02)


def ratchet():     # one ratchet / wrench turn tick
    d = 0.06; s = np.zeros(int(d * SR))
    place(s, tone(3400, 0.03, 0.006, (1, 0.4)) + hp(noise(0.03), 4000) * env(int(0.03 * SR), 0.004), 0)
    return fade(norm(s, 0.55), 0.001, 0.01)


# ------------------------------------------------------------ one-shots
def torch_on():    # gas whoosh then pop
    d = 0.5; t = T(d)
    s = lp(noise(d), 1200) * np.minimum(1, t / 0.15) * env(len(t), 0.4)
    place(s, lp(noise(0.05), 400) * env(int(0.05 * SR), 0.01) * 2, 0.08)
    return fade(norm(s, 0.7), 0.002, 0.08)


def bolt_free():   # bolt comes loose and drops in the tray
    d = 0.3; s = np.zeros(int(d * SR))
    place(s, tone(2100, 0.2, 0.05, (1, 0.6, 0.3)), 0)
    place(s, tone(2600, 0.15, 0.03, (1, 0.5)) * 0.6, 0.09)
    return fade(norm(s, 0.6))


def snap():        # part seats in place
    d = 0.2; s = lp(noise(d), 500) * env(int(d * SR), 0.03) + tone(140, d, 0.05) * 0.5
    place(s, hp(noise(0.01), 2000) * 0.5, 0)
    return fade(norm(s, 0.75))


def torque_click():  # the wrench's click at its setting
    d = 0.08; s = tone(2600, d, 0.008, (1, 0.7, 0.3)) + hp(noise(d), 3000) * env(int(d * SR), 0.004)
    return fade(norm(s, 0.8), 0.001, 0.01)


def hammer():      # hammer on sheet steel
    d = 0.4; s = lp(noise(d), 1500) * env(int(d * SR), 0.015)
    for f, a in ((520, 1), (1310, 0.6), (2210, 0.35), (3400, 0.2)):
        s += tone(f, d, 0.12, (1,)) * a * 0.4
    return fade(norm(s, 0.8), 0.001, 0.05)


def strip():       # insulation pulled off
    d = 0.18; t = T(d)
    s = bp(noise(d), 1500, 5000) * np.linspace(1, 0.3, len(t))
    return fade(norm(s, 0.5), 0.005, 0.03)


def beep():        # multimeter beep
    return fade(norm(np.sin(2 * np.pi * 2200 * T(0.14)), 0.4), 0.003, 0.01)


def clank():       # something dropped / forced
    d = 0.35; s = np.zeros(int(d * SR))
    for k, f in enumerate((900, 1350, 700)):
        place(s, tone(f, 0.2, 0.05, (1, 0.5, 0.25)), k * 0.04)
    place(s, lp(noise(0.06), 600) * 2 * env(int(0.06 * SR), 0.02), 0)
    return fade(norm(s, 0.7))


def chime(notes, step=0.09, tau=0.3, peak=0.55):
    d = step * len(notes) + 0.5; s = np.zeros(int(d * SR))
    for k, f in enumerate(notes):
        place(s, tone(f, 0.5, tau, (1, 0.25, 0.08)), k * step)
    return fade(norm(s, peak), 0.003, 0.1)


def buzz():        # major error
    t = T(0.35); s = np.sign(np.sin(2 * np.pi * 110 * t)) * 0.5 + np.sin(2 * np.pi * 116 * t) * 0.5
    return fade(norm(s, 0.45), 0.005, 0.05)


SOUNDS = {
    "Weld": weld, "Grind": grind, "Brush": brush, "Spray": spray, "Creak": creak, "Screw": screw, "Ratchet": ratchet,
    "TorchOn": torch_on, "BoltFree": bolt_free, "Snap": snap, "TorqueClick": torque_click, "Hammer": hammer,
    "Strip": strip, "Beep": beep, "Clank": clank,
    "Minor": lambda: chime((523, 440), step=0.08, tau=0.12, peak=0.35),
    "Major": buzz,
    "Stage": lambda: chime((659, 880)),
    "Pass": lambda: chime((784, 988, 1175, 1568)),
    "Fail": lambda: chime((392, 330, 262), step=0.13, tau=0.2, peak=0.5),
    "Click": lambda: fade(norm(tone(1800, 0.04, 0.008), 0.35), 0.001, 0.01),
}


def write(path, x):
    x = np.clip(x, -1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


lengths = {}
script = ["/* GENERATED by mods/HARMONIE_SVU3Sandbox/tools/gen_cfc_sounds.py -- every",
          "   sound here is synthesized by that script (no recorded audio). */", "module Base", "{"]
for name, fn in SOUNDS.items():
    x = fn()
    full = "HCFC_" + name
    lengths[full] = int(len(x) / SR * 1000)
    for lvl in LEVELS:
        sname = full if lvl == 100 else "%s_v%d" % (full, lvl)
        write(os.path.join(SOUND_DIR, sname + ".wav"), x * lvl / 100)
        script += ["    sound %s" % sname, "    {", "        category = UI,", "        clip", "        {",
                   "            file = media/sound/%s.wav," % sname, "            distanceMax = 10,", "        }", "    }", ""]
script.append("}")
open(SCRIPT, "w").write("\n".join(script) + "\n")
with open(LENGTHS, "w") as f:
    f.write("-- GENERATED by tools/gen_cfc_sounds.py: each minigame sound's length in ms\n")
    f.write("HCFC_SOUND_LENGTH = {\n")
    for k, v in lengths.items():
        f.write("    %s = %d,\n" % (k, v))
    f.write("}\nHCFC_SOUND_LEVELS = { %s }\n" % ", ".join(str(l) for l in LEVELS))
print("sounds", len(SOUNDS), "files", len(SOUNDS) * len(LEVELS))
