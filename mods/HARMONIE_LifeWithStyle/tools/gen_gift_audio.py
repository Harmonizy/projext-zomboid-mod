#!/usr/bin/env python3
"""HARMONIE - Life With Style 1.8.0: the Battered Gift Box's music and sounds.

All synthesised here (numpy); the tunes are old carols in the public domain
(Jingle Bells, J. Pierpont 1857; Deck the Halls, Welsh, 16th c.; We Wish You a
Merry Christmas, English traditional), the arrangement and the suspense track
are ours. Writes 42/media/sound/LWSGift_*.ogg and the sound script.
    /usr/bin/python3 tools/gen_gift_audio.py
"""
import os, subprocess, wave
import numpy as np
from concurrent.futures import ThreadPoolExecutor

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(os.path.dirname(HERE), "42", "media")
OUT = os.path.join(MEDIA, "sound")
os.makedirs(OUT, exist_ok=True)
R = np.random.RandomState(24)
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(n):
    """'F#5' -> Hz"""
    s = NOTE[n[0]] + (1 if "#" in n else -1 if "b" in n else 0) + 12 * (int(n[-1]) + 1)
    return 440.0 * 2 ** ((s - 69) / 12)


def tt(d):
    return np.arange(int(d * SR)) / SR


def bell(f, d=1.3, v=1.0):          # music box / celesta
    t = tt(d)
    return v * (np.sin(2 * np.pi * f * t) * np.exp(-t * 3.4) + 0.42 * np.sin(2 * np.pi * f * 3.0 * t) * np.exp(-t * 7)
                + 0.18 * np.sin(2 * np.pi * f * 5.42 * t) * np.exp(-t * 14)) * np.minimum(1, t * 500)


def pluck(f, d=0.5, v=1.0):         # chip-ish pizzicato
    t = tt(d)
    w = sum(np.sin(2 * np.pi * f * k * t) / k ** 1.6 * np.exp(-t * (5 + 2.4 * k)) for k in range(1, 7))
    return v * w * np.minimum(1, t * 300)


def pad(f, d, v=1.0):
    t = tt(d)
    e = np.minimum(1, t / 0.12) * np.minimum(1, np.maximum(0, (d - t)) / 0.18)
    w = sum(np.sin(2 * np.pi * f * k * t * (1 + 0.0012 * s) + s) / k ** 2 for k in (1, 2, 3) for s in (-1, 1))
    return v * 0.5 * w * e


def noise(d, lo=0, hi=20000):
    n = int(d * SR)
    s = np.fft.rfft(R.randn(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    s[(f < lo) | (f > hi)] = 0
    x = np.fft.irfft(s, n)
    return x / (np.abs(x).max() + 1e-9)


SLEIGH_N = noise(0.22, 5200, 15000)
def sleigh(v=1.0):
    t = tt(0.22)
    r = sum(np.sin(2 * np.pi * f * t + p) for f, p in ((6210, 0), (7480, 1), (8930, 2), (11050, 3))) / 4
    return v * (0.6 * SLEIGH_N + 0.5 * r) * np.exp(-t * 24) * np.minimum(1, t * 900)


def kick(f0=95, f1=42, d=0.4, v=1.0):
    t = tt(d)
    return v * np.sin(2 * np.pi * (f1 * t + (f0 - f1) / 26 * (1 - np.exp(-t * 26)))) * np.exp(-t * 9) * np.minimum(1, t * 900)


def add(buf, x, at, wrap=False):
    i = int(at * SR)
    if wrap:
        idx = (i + np.arange(len(x))) % len(buf)
        np.add.at(buf, idx, x)
        return
    n = min(len(x), len(buf) - i)
    if n > 0:
        buf[i:i + n] += x[:n]


def echo(x, wrap, taps=((0.19, 0.20), (0.31, 0.13), (0.47, 0.08))):
    out = x.copy()
    for d, g in taps:
        k = int(d * SR)
        out += g * (np.roll(x, k) if wrap else np.concatenate([np.zeros(k), x[:-k]]))
    return out


def loud(x):                         # rough loudness (rms of the loud parts)
    n = SR // 5
    f = x[:len(x) // n * n].reshape(-1, n)
    r = np.sqrt((f ** 2).mean(1))
    r = r[r > 0.25 * r.max()]
    return 20 * np.log10(np.sqrt((r ** 2).mean()) + 1e-9)


def write(name, x, db, q=4):
    x = np.asarray(x, float)
    x = np.concatenate([x, np.zeros(max(0, SR // 4 - len(x)))])
    x = x * 10 ** ((db - loud(x)) / 20)
    x = np.tanh(x * 1.1) / 1.1 if np.abs(x).max() > 0.8 else x
    x = np.clip(x, -0.97, 0.97)
    w = os.path.join(OUT, name + ".tmp.wav")
    with wave.open(w, "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR)
        f.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", w, "-c:a", "libvorbis", "-q:a", str(q), "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(w)
    print("%-22s %5.1f s  %6.1f dB  peak %.2f" % (name, len(x) / SR, loud(x), np.abs(x).max()))


# ---------------------------------------------------------------- carols
# (note, beats); chords one per bar
JINGLE = "B4:1 B4:1 B4:2 B4:1 B4:1 B4:2 B4:1 D5:1 G4:1.5 A4:.5 B4:4 C5:1 C5:1 C5:1.5 C5:.5 C5:1 B4:1 B4:1 B4:.5 B4:.5 B4:1 A4:1 A4:1 B4:1 A4:2 D5:2 " \
         "B4:1 B4:1 B4:2 B4:1 B4:1 B4:2 B4:1 D5:1 G4:1.5 A4:.5 B4:4 C5:1 C5:1 C5:1.5 C5:.5 C5:1 B4:1 B4:1 B4:.5 B4:.5 D5:1 D5:1 C5:1 A4:1 G4:4"
JCH = "G G G G C G A D G G G G C G D G".split()
DECK = "D5:1.5 C5:.5 B4:1 A4:1 G4:1 A4:1 B4:1 G4:1 A4:.5 B4:.5 C5:.5 A4:.5 B4:1.5 A4:.5 G4:1 F#4:1 G4:2 " * 2 + \
       "A4:1.5 B4:.5 C5:1 A4:1 B4:1.5 C5:.5 D5:1 A4:1 B4:.5 C#5:.5 D5:1 E5:.5 F#5:.5 G5:1 F#5:1 E5:1 D5:2 " + \
       "D5:1.5 C5:.5 B4:1 A4:1 G4:1 A4:1 B4:1 G4:1 E5:.5 E5:.5 E5:.5 E5:.5 D5:1.5 C5:.5 B4:1 A4:1 G4:2"
DCH = "G G D G G G D G D G A D G G C G".split()
WISH = "D4:1 G4:1 G4:.5 A4:.5 G4:.5 F#4:.5 E4:1 E4:1 E4:1 A4:1 A4:.5 B4:.5 A4:.5 G4:.5 F#4:1 D4:1 D4:1 B4:1 B4:.5 C5:.5 B4:.5 A4:.5 G4:1 E4:1 D4:.5 D4:.5 E4:1 A4:1 F#4:1 G4:2 " \
       "D4:1 G4:1 G4:1 G4:1 F#4:2 F#4:1 G4:1 F#4:1 E4:1 D4:2 A4:1 B4:1 A4:.5 A4:.5 G4:.5 G4:.5 D5:1 D4:1 D4:.5 D4:.5 E4:1 A4:1 F#4:1 G4:2"
WCH = "G C A D B E C G G D A D D G C G".split()
CH = {"G": ("G2", "B3", "D4", "G4"), "C": ("C3", "C4", "E4", "G4"), "A": ("A2", "A3", "C#4", "G4"), "D": ("D3", "A3", "C4", "F#4"),
      "B": ("B2", "B3", "D#4", "A4"), "E": ("E2", "B3", "E4", "G4")}


def tune(s):
    return [(p.split(":")[0], float(p.split(":")[1])) for p in s.split()]


def carols():
    parts = []       # (melody, chords, beats a bar, bpm, pickup beats)
    for mel, ch, bar, bpm, pick in ((JINGLE, JCH, 4, 176, 0), (DECK, DCH, 4, 160, 0), (WISH, WCH, 3, 168, 1)):
        parts.append((tune(mel), ch, bar, 60 / bpm, pick))
    total = sum((len(c) * bar + p) * b for _, c, bar, b, p in parts) + 0.4
    m, acc, perc = (np.zeros(int(total * SR)) for _ in range(3))
    at = 0.0
    for mel, ch, bar, b, pick in parts:
        assert abs(sum(d for _, d in mel) - (len(ch) * bar + pick)) < 1.01, (sum(d for _, d in mel), len(ch) * bar, pick)
        t = at
        for n, d in mel:
            f = hz(n) * 2
            add(m, bell(f, min(1.8, 0.7 + d * b), 0.9 + 0.1 * R.rand()), t, True)
            add(m, bell(f / 2, 0.9, 0.22), t, True)
            t += d * b
        t = at + pick * b
        for i, c in enumerate(ch):
            root, *up = CH[c]
            add(acc, pluck(hz(root), 0.7, 0.95), t, True)
            if bar == 4:
                add(acc, pluck(hz(root) * 1.5, 0.6, 0.6), t + 2 * b, True)
            for k in ((1, 3) if bar == 4 else (1, 2)):
                for u in up:
                    add(acc, pluck(hz(u), 0.34, 0.30), t + k * b, True)
            for u in up[:2]:
                add(acc, pad(hz(u), bar * b, 0.085), t, True)
            for k in range(bar * 2):
                add(perc, sleigh(0.55 if k % 2 == 0 else 0.26), t + k * b / 2, True)
            t += bar * b
        at = t
    x = echo(m, True) * 0.62 + acc * 0.55 + perc * 0.20
    write("LWSGift_Carols", x, -23, 4)


# ---------------------------------------------------------------- suspense: 6.6 s, the last beat lands at 6.2
def suspense():
    T = 6.6
    x = np.zeros(int(T * SR))
    t = tt(T)
    # low strings: a climbing minor cluster
    for f0, g in ((55, .42), (58.27, .22), (82.4, .24), (110, .16), (116.5, .10)):
        up = 1 + 0.06 * np.clip((t - 3.4) / 2.8, 0, 1) ** 2
        ph = 2 * np.pi * np.cumsum(f0 * up) / SR
        x += g * (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.33 * np.sin(3 * ph) + 0.2 * np.sin(4 * ph)) * (0.35 + 0.65 * t / T) * (0.80 + 0.20 * np.sin(2 * np.pi * (5 + 3.5 * t / T) * t))
    # heartbeat / timpani: faster and faster
    at, gap = 0.15, 0.86
    while at < 6.1:
        add(x, kick(105, 46, 0.5, 0.95 * (0.6 + 0.4 * at / T)), at)
        add(x, kick(90, 40, 0.4, 0.55), at + min(0.2, gap * 0.36))
        at += gap
        gap = max(0.17, gap * 0.855)
    # ticking
    at, gap = 0.4, 0.43
    while at < 6.15:
        c = tt(0.03)
        add(x, 0.20 * np.sin(2 * np.pi * 3100 * c) * np.exp(-c * 190), at)
        at += gap
        gap = max(0.075, gap * 0.94)
    # plucked minor arpeggio climbing by half steps
    base = [hz(n) for n in ("A3", "C4", "E4", "A4", "E4", "C4")]
    at, i = 1.2, 0
    while at < 6.1:
        add(x, pluck(base[i % 6] * 2 ** (i // 6 / 12), 0.3, 0.15 + 0.13 * at / T), at)
        at += 0.17 - 0.07 * at / T
        i += 1
    # snare roll and a rising sweep at the end
    ro = noise(2.6, 900, 9000)
    q = tt(2.6)
    x[int(3.6 * SR):int(3.6 * SR) + len(q)] += 0.30 * ro * (q / 2.6) ** 2 * (0.55 + 0.45 * np.abs(np.sin(2 * np.pi * 13 * q)))
    q = tt(1.9)
    ph = 2 * np.pi * np.cumsum(220 * 2 ** (q / 1.9 * 2.6)) / SR
    add(x, 0.13 * (np.sin(ph) + 0.4 * np.sin(2 * ph)) * (q / 1.9) ** 2, 4.3)
    x *= np.where(t > 6.22, np.exp(-(t - 6.22) * 26), 1)      # a held breath before the lid
    write("LWSGift_Suspense", x, -19, 4)


# ---------------------------------------------------------------- effects
def fx():
    J = []
    t = tt(0.09)
    J.append(("LWSGift_Hover", np.sin(2 * np.pi * (520 + 1500 * t) * t) * np.exp(-t * 38), -27))
    x = np.zeros(int(0.5 * SR))
    for i, n in enumerate(("G5", "C6", "E6")):
        add(x, bell(hz(n), 0.4, 0.7), i * 0.055)
    J.append(("LWSGift_Pick", x, -21))
    # rattle: paper + something inside
    for k in (1, 2, 3):
        x = np.zeros(int(0.42 * SR))
        for i in range(5 + k):
            c = noise(0.07, 700 + 200 * k, 6500)
            q = tt(0.07)
            add(x, c * np.exp(-q * 55) * (0.5 + 0.5 * R.rand()), 0.05 * i + 0.012 * R.rand())
            add(x, kick(210 + 40 * R.rand(), 120, 0.09, 0.8), 0.05 * i + 0.01)
        J.append(("LWSGift_Rattle%d" % k, x, -22))
    # the light climbs one step (4 of them, higher each time)
    for k, root in enumerate(("C5", "E5", "G5", "C6"), 1):
        x = np.zeros(int(0.95 * SR))
        for i, r in enumerate((1, 1.26, 1.5, 2)):
            add(x, bell(hz(root) * r, 0.8, 0.6), i * 0.045)
        q = tt(0.4)
        add(x, 0.18 * noise(0.4, 3000, 12000) * (q / 0.4) ** 1.5 * np.exp(-np.maximum(0, q - 0.33) * 60), 0)
        J.append(("LWSGift_Step%d" % k, x, -20))
    # the lid goes: thump + paper + whoosh
    x = np.zeros(int(0.9 * SR))
    add(x, kick(150, 48, 0.5, 1.2), 0)
    q = tt(0.5)
    add(x, 0.8 * noise(0.5, 500, 8000) * np.exp(-q * 10), 0)
    q = tt(0.8)
    add(x, 0.35 * noise(0.8, 1500, 12000) * np.exp(-((q - 0.16) / 0.13) ** 2), 0)
    J.append(("LWSGift_Lid", x, -17))
    # stings
    def sting(rows, d, sparkle=0, boom=False, db=-19):
        x = np.zeros(int(d * SR))
        for at, notes, v in rows:
            for n in notes:
                add(x, bell(hz(n), 1.8, v), at)
                add(x, pad(hz(n) / 2, min(1.2, d - at - 0.05), v * 0.42), at)
        for i in range(sparkle):
            add(x, bell(hz("C7") * 2 ** (R.choice([0, 2, 4, 7, 9, 12]) / 12), 0.5, 0.13), 0.3 + (d - 1.0) * i / sparkle)
        if boom:
            add(x, kick(120, 34, 1.2, 1.5), 0)
            q = tt(1.6)
            add(x, 0.45 * noise(1.6, 3500, 15000) * np.exp(-q * 3.2), 0)
        return echo(x, False), db
    x, db = sting([(0, ("C5", "E5"), .6), (.13, ("G5",), .7)], 1.5); J.append(("LWSGift_Win_common", x, db - 2))
    x, db = sting([(0, ("G4", "D5"), .55), (.13, ("B4", "G5"), .6), (.26, ("D5", "B5"), .7), (.42, ("G5", "D6"), .8)], 2.2, 6); J.append(("LWSGift_Win_rare", x, db - 1))
    x, db = sting([(0, ("C4", "G4", "E5"), .55), (.15, ("F4", "A4", "F5"), .55), (.30, ("G4", "B4", "G5"), .6), (.50, ("C5", "E5", "G5", "C6"), .8), (.95, ("C5", "G5", "E6"), .7)], 3.3, 14, True)
    J.append(("LWSGift_Win_epic", x, db))
    x, db = sting([(0, ("A3", "E4", "C5"), .5), (.17, ("C4", "G4", "E5"), .55), (.34, ("D4", "A4", "F#5"), .6), (.55, ("E4", "B4", "G#5", "B5"), .7),
                   (.80, ("A4", "E5", "A5", "C#6"), .85), (1.35, ("D5", "A5", "F#6"), .7), (1.75, ("A4", "E5", "C#6", "A6"), .85)], 5.2, 30, True)
    # sleigh bells galloping by for the buck
    for i in range(16):
        add(x, sleigh(0.55 * np.exp(-((i - 7) / 5) ** 2)), 1.9 + i * 0.13 + (0.04 if i % 2 else 0))
    J.append(("LWSGift_Win_legend", x, db + 1))
    # coal: a sad trombone and a clonk
    x = np.zeros(int(2.6 * SR))
    for at, n, d in ((0, "Bb3", .34), (.38, "A3", .34), (.76, "G#3", .34), (1.14, "G3", 1.1)):
        q = tt(d)
        vib = 1 + (0.012 * np.sin(2 * np.pi * 5.5 * q) * (d > .5)) - 0.05 * np.clip(q - 0.5, 0, 1) * (d > .5)
        ph = 2 * np.pi * np.cumsum(hz(n) * vib) / SR
        w = sum(np.sin(k * ph) / k ** 0.9 * np.exp(-k * 0.12) for k in range(1, 10))
        add(x, 0.4 * w * np.minimum(1, q / 0.04) * np.minimum(1, (d - q) / 0.06), at)
    add(x, kick(320, 150, 0.18, 1.2), 2.25)
    add(x, kick(260, 120, 0.12, 0.6), 2.38)
    J.append(("LWSGift_Win_coal", x, -20))
    # peeking: a wobbly x-ray hum
    q = tt(0.9)
    x = np.sin(2 * np.pi * (640 * q + 26 * np.sin(2 * np.pi * 7 * q))) * np.sin(np.pi * q / 0.9) ** 0.7 * 0.6
    add(x, bell(hz("E7"), 0.5, 0.5), 0.35)
    J.append(("LWSGift_Peek", x, -23))
    x = np.zeros(int(0.9 * SR))
    for i, n in enumerate(("D6", "G6", "B6")):
        add(x, bell(hz(n), 0.7, 0.6), i * 0.09)
    add(x, sleigh(1.2), 0.02); add(x, sleigh(0.9), 0.18)
    J.append(("LWSGift_Got", x, -22))
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(lambda j: write(*j), J))


def script():
    names = sorted(f[:-4] for f in os.listdir(OUT) if f.startswith("LWSGift_") and f.endswith(".ogg"))
    L = ["/* GENERATED by tools/gen_gift_audio.py -- do not edit. */", "module Base", "{"]
    for n in names:
        L += ["    sound %s" % n, "    {", "        category = UI,"] + (["        loop = true,"] if n == "LWSGift_Carols" else []) + \
             ["        clip", "        {", "            file = media/sound/%s.ogg," % n, "            distanceMax = 10,", "        }", "    }", ""]
    L.append("}")
    open(os.path.join(MEDIA, "scripts", "HARMONIE_LWS_gift_sounds.txt"), "w", newline="\n").write("\n".join(L) + "\n")
    print(len(names), "sounds,", round(sum(os.path.getsize(os.path.join(OUT, n + ".ogg")) for n in names) / 1024), "KB")


if __name__ == "__main__":
    carols(); suspense(); fx(); script()
