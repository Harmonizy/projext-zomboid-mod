# HARMONIE - ROCK N ROLE: our own sounds of the abilities.
#   python3 tools/sounds_rnr.py          (needs numpy)
# writes 42/media/sound/RNR_<name>.wav (44.1 kHz, mono: the game places them in
# the world) and the script 42/media/scripts/RNR_sounds.txt. Everything is
# computed here: no recording, no sample of anybody.
# 1.18.0: every sound is built of layers (hit, body, air, tail), runs through a
# small room and a soft limiter, so that it has weight instead of a bare beep.
# A new one: add a function to the list at the end.
import os
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, '..', '42', 'media')
SR = 44100
rng = np.random.default_rng(17)
TAU = 2 * np.pi


# ------------------------------------------------------------------ tools
def t(sec): return np.arange(int(SR * sec)) / SR
def fade(x, a=.004, r=.05):
    n, m = max(1, int(SR * a)), max(1, int(SR * r))
    x = x.copy(); x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m) ** 1.5; return x
def noise(sec): return rng.uniform(-1, 1, int(SR * sec))
def band(x, lo, hi, k=4):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(q, 1)) ** k) / (1 + (q / hi) ** k)
    return np.fft.irfft(f, len(x))
def norm(x): return x / max(1e-9, np.abs(x).max())
def tone(f, sec, parts=((1, 1),)):
    f = np.broadcast_to(f, (int(SR * sec),)); ph = TAU * np.cumsum(f) / SR
    return sum(a * np.sin(ph * k) for k, a in parts)
def mix(sec, *at):
    out = np.zeros(int(SR * sec))
    for s, x in at:
        i = int(SR * s); x = x[:max(0, len(out) - i)]; out[i:i + len(x)] += x
    return out
def add(*xs):
    out = np.zeros(max(len(x) for x in xs))
    for x in xs: out[:len(x)] += x
    return out
def sweep(sec, points, wide=.5):
    """air that moves: noise through a band whose middle goes along points [(time, Hz)]"""
    n, size = int(SR * sec), 1024
    src, out, win = rng.uniform(-1, 1, n + size), np.zeros(n + size), np.hanning(size)
    q = np.fft.rfftfreq(size, 1 / SR)
    ts, fs = zip(*points)
    for i in range(0, n, size // 4):
        mid = np.exp(np.interp(i / SR, ts, np.log(fs)))
        g = np.exp(-(np.log(np.maximum(q, 20) / mid) / wide) ** 2)
        out[i:i + size] += np.fft.irfft(np.fft.rfft(src[i:i + size] * win) * g, size) * win
    return norm(out[:n])
def env(x, *points):
    ts, vs = zip(*points)
    return x * np.interp(np.arange(len(x)) / SR, ts, vs)
def room(x, sec=.7, wet=.22, dark=4500):
    """a small room: many weak echoes that get darker"""
    k = rng.normal(0, 1, int(SR * sec)) * np.exp(-np.arange(int(SR * sec)) / SR * 6.9 / sec)
    k = band(k, 180, dark); k /= np.sqrt((k ** 2).sum())
    n = len(x) + len(k)
    y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(k, n), n)
    out = np.zeros(n); out[:len(x)] = x
    return fade(out + wet * y, .002, .12)
def warm(x, drive=1.4): return np.tanh(norm(x) * drive) / np.tanh(drive)
def bell(f, sec, k=3., parts=((1, 1, 1), (2.0, .5, 1.5), (2.99, .32, 2.2), (4.2, .2, 3.2), (5.4, .11, 4.5))):
    x = t(sec)
    return fade(sum(a * np.sin(TAU * f * m * x + i) * np.exp(-x * k * d) for i, (m, a, d) in enumerate(parts)), .002, .05)
def boom(f=52, sec=.7, k=7., fall=60, v=1.):
    x = t(sec)
    return v * (np.sin(TAU * np.cumsum(f + fall * np.exp(-x * 28)) / SR) * np.exp(-x * k) + .35 * band(rng.uniform(-1, 1, len(x)), 90, 700) * np.exp(-x * 22))
def crack(sec=.12, lo=900, hi=9000, k=45, v=1.): x = t(sec); return v * band(noise(sec), lo, hi) * np.exp(-x * k)
def pluck(f, sec=.5, k=6., bright=8):
    x = t(sec)
    return fade(sum(np.sin(TAU * f * n * x) / n ** 1.15 * np.exp(-x * k * (1 + .35 * n)) for n in range(1, bright)), .002, .04)
def pad(fs, sec, a=.25):
    x = t(sec)
    y = sum(np.sin(TAU * f * d * x + i * j) for i, f in enumerate(fs) for j, d in enumerate((.996, 1., 1.005)))
    return norm(y) * np.minimum(1, x / a) * np.minimum(1, (sec - x) / (sec * .5))
def ping(f, sec=.35, k=11): return bell(f, sec, k, ((1, 1, 1), (2.76, .3, 1.8), (5.4, .12, 3)))
def ring(fs, sec, k): x = t(sec); return sum(a * np.sin(TAU * f * x + f) * np.exp(-x * k * (1 + i * .3)) for i, (f, a) in enumerate(fs))


# ------------------------------------------------------------------ under every use
def use():          # any Active: a short breath of air into a clear note
    return room(mix(.42, (0, env(sweep(.24, [(0, 500), (.2, 3600)], .5), (0, 0), (.15, .55), (.24, 0))), (.13, ping(784, .28, 13) * .6), (.15, ping(1175, .26, 14) * .45), (.13, boom(95, .2, 18, 50) * .5)), .45, .3)
def ult():          # an ultimate: it draws in, then lands
    rise = env(sweep(.5, [(0, 260), (.45, 5200)], .6), (0, 0), (.42, .75), (.5, 0)) + .3 * env(tone(np.linspace(110, 440, int(SR * .5)), .5, ((1, 1), (2, .4))), (0, 0), (.44, 1), (.5, 0))
    hit = add(boom(46, 1., 4.5, 90) * 1.2, crack(.2, 500, 8000, 26, .7))
    return room(warm(mix(1.55, (0, rise * .8), (.46, hit), (.46, pad((196, 293.7, 392), 1., .01) * .32), (.47, bell(587, .9, 4) * .22)), 1.7), 1.1, .3)


# ------------------------------------------------------------------ fighting
def power():
    grow = env(tone(np.linspace(70, 150, int(SR * .5)), .5, tuple((n, 1 / n) for n in range(1, 9))), (0, 0), (.4, .8), (.5, .1))
    return room(warm(mix(1.2, (0, band(grow, 60, 1800)), (.4, boom(58, .7, 6, 100)), (.4, crack(.18, 700, 6000, 28, .6)), (.42, ring(((880, .3), (1320, .2), (1760, .12)), .7, 7))), 2.2), .7, .22)
def whoosh():
    return room(mix(.6, (0, env(sweep(.5, [(0, 500), (.2, 3400), (.5, 700)], .55), (0, 0), (.2, 1), (.5, 0))), (.04, env(sweep(.36, [(0, 180), (.16, 700), (.36, 200)], .5), (0, 0), (.16, .8), (.36, 0)))), .4, .18)
def shock():
    x = t(.8)
    arc = band(np.sign(np.sin(TAU * 118 * x)) * rng.uniform(.2, 1, len(x)), 1400, 11000) * np.exp(-x * 4.5) * (rng.uniform(0, 1, len(x) // 441 + 1).repeat(441)[:len(x)] > .35)
    return room(warm(mix(1.1, (0, arc * .8), (0, crack(.12, 1500, 14000, 30)), (.01, boom(60, .6, 8, 140)), (0, tone(np.linspace(2600, 300, int(SR * .12)), .12) * .4)), 1.9), .8, .26)
def slam():
    grit = sum(mix(1.1, (.05 + .5 * rng.random(), crack(.08, 400, 5000, 60, .16 + .2 * rng.random()))) for _ in range(26))
    return room(warm(mix(1.3, (0, boom(38, 1.1, 4, 120) * 1.4), (0, crack(.22, 120, 3500, 18, .9)), (0, grit)), 2.4), .9, .24)
def guard():
    clang = ring(((410, 1), (663, .7), (1045, .5), (1570, .4), (2280, .25), (3310, .15)), .9, 6)
    return room(warm(mix(1., (0, clang), (0, crack(.05, 800, 7000, 80, .9)), (0, boom(85, .3, 14, 60) * .8)), 1.4), .7, .24)
def herd():
    def step(v): return add(boom(62 + 14 * rng.random(), .2, 22, 60) * v, crack(.05, 200, 1600, 70, .35 * v))
    at = [(i * .118 + d, step(v * (.55 + .5 * np.sin(np.pi * (i + 1) / 10)))) for i in range(9) for d, v in ((0, 1), (.036, .7), (.066, .85))]
    return room(warm(mix(1.35, *at), 1.8), .5, .16)
def flash():
    whine = env(tone(np.linspace(1800, 6200, int(SR * .22)), .22), (0, 0), (.2, .28), (.22, 0))
    return room(mix(1.2, (0, whine), (.2, crack(.3, 900, 15000, 14)), (.2, boom(90, .3, 12, 120)), (.22, ring(((4180, .22), (5230, .14)), .9, 4))), .9, .3)
def smoke():
    pop = env(sweep(1.4, [(0, 2600), (.15, 1300), (1.4, 420)], .8), (0, 0), (.02, 1), (.2, .55), (1.4, 0))
    return room(mix(1.4, (0, crack(.05, 700, 5000, 70)), (.01, boom(70, .3, 14, 60) * .8), (.02, pop)), .5, .16)
def draw():
    slide = env(sweep(.3, [(0, 2600), (.26, 8200)], .45), (0, 0), (.24, .9), (.3, 0))
    sing = ring(((2630, .5), (3910, .36), (5270, .24), (6840, .14), (1320, .2)), .9, 4.2)
    return room(mix(1.1, (0, slide), (.2, sing), (.2, crack(.04, 2500, 12000, 90, .5))), .7, .24)
def heart():
    def thump(v): return add(boom(46, .24, 15, 42, v), crack(.03, 60, 260, 60, .4 * v))
    return room(mix(1.6, (0, thump(1)), (.19, thump(.7)), (.76, thump(1)), (.95, thump(.7)), (0, env(sweep(1.5, [(0, 200), (1.5, 260)], .5), (0, 0), (.7, .1), (1.5, 0)))), .3, .12)
def whistle():
    x = t(.62)
    pea = 1 + .055 * np.sign(np.sin(TAU * 31 * x + .6 * np.sin(TAU * 7 * x)))
    y = tone(2380 * pea, .62, ((1, 1), (2, .25), (3, .1))) * (.7 + .3 * np.sin(TAU * 31 * x)) + band(noise(.62), 2000, 6500) * .35
    return room(env(y, (0, 0), (.03, 1), (.5, .95), (.62, 0)), .7, .24)
def horn():
    x = t(1.25)
    f = 146.8 * (1 + .012 * np.sin(TAU * 5.2 * x) * np.minimum(1, x * 2)) * np.minimum(1, .93 + x * .8)
    y = sum(tone(f * m, 1.25, tuple((k, 1 / k ** .75) for k in range(1, 14))) * a for m, a in ((1, 1), (1.004, .7), (1.498, .35)))
    return room(env(band(np.tanh(norm(y) * 1.8), 90, 2100), (0, 0), (.09, 1), (.85, .9), (1.25, 0)), 1.2, .32)
def radio():
    talk = band(noise(.3), 600, 3000) * (.35 + .65 * (rng.uniform(0, 1, 40).repeat(int(SR * .3) // 40 + 1)[:int(SR * .3)]))
    return room(mix(.55, (0, crack(.03, 700, 6000, 110)), (.04, fade(talk * .55, .005, .03)), (.36, fade(tone(1180, .07, ((1, 1), (3, .2))) * .5, .002, .015)), (.45, crack(.02, 900, 5000, 130, .7))), .2, .1)


# ------------------------------------------------------------------ people, body
def breath():
    return room(mix(1.5, (0, env(sweep(.7, [(0, 700), (.5, 1700), (.7, 1300)], .5), (0, 0), (.45, .8), (.7, 0))), (.72, env(sweep(.75, [(0, 1300), (.75, 420)], .55), (0, 0), (.12, 1), (.75, 0)))), .3, .12)
def anthem():
    beat = mix(1.7, (0, boom(62, .4, 10, 60)), (.42, boom(62, .4, 10, 60) * .7), (.84, boom(62, .5, 9, 60)))
    strum = [(s + i * .016, pluck(f, 1.1, 2.4, 12) * .4) for s, c in ((0, (196, 247, 294, 392)), (.42, (220, 277, 330, 440)), (.84, (247, 311, 370, 494))) for i, f in enumerate(c)]
    return room(warm(mix(2., (0, beat * .8), *strum), 1.5), .9, .26)
def feast():
    sizzle = env(band(noise(1.1), 3000, 12000) * (rng.uniform(.2, 1, 180).repeat(int(SR * 1.1) // 180 + 1)[:int(SR * 1.1)]), (0, 0), (.08, .32), (1.1, 0))
    return room(mix(1.5, (0, ping(1568, .4, 9) * .55), (.09, ping(1976, .5, 8) * .5), (.05, sizzle), (.3, pluck(392, .8, 4) * .45), (.38, pluck(494, .8, 4) * .45), (.46, pluck(587, .9, 3.6) * .5)), .7, .24)
def calm():
    return room(mix(2.4, (0, pad((220, 277.2, 329.6, 440), 2.3, .5) * .6), (.1, bell(440, 1.8, 2.2) * .35), (.7, bell(659, 1.6, 2.4) * .28), (0, env(sweep(2.2, [(0, 400), (1.1, 900), (2.2, 350)], .7), (0, 0), (1, .14), (2.2, 0)))), 1.6, .4)
def temple(): return room(mix(2.8, (0, bell(294, 2.8, 1.2) + .5 * bell(296, 2.8, 1.3)), (0, crack(.03, 300, 2500, 90, .5))), 1.6, .3)
def quiet():
    return room(mix(1., (0, env(sweep(.95, [(0, 900), (.95, 220)], .6), (0, 0), (.3, .9), (.95, 0))), (.1, env(tone(np.linspace(330, 130, int(SR * .8)), .8, ((1, 1), (2, .3))), (0, 0), (.3, .22), (.8, 0)))), .9, .3)
def drum():
    def hit(f, v): return v * add(boom(f, .45, 9, f * 1.1), crack(.06, 500, 6000, 55, .4))
    return room(warm(mix(1.4, (0, hit(78, 1)), (.2, hit(78, .7)), (.4, hit(108, .9)), (.52, hit(108, .8)), (.66, hit(70, 1.2))), 1.6), .8, .24)
def lull(): return room(mix(2.4, *[(i * .26, add(pluck(f, 1.3, 2.6, 5), .4 * bell(f, 1.2, 3.5)) * .7) for i, f in enumerate((784, 659, 523, 587, 523))]), 1.4, .34)


# ------------------------------------------------------------------ work
def hone(): return room(mix(.5, (0, env(sweep(.4, [(0, 2600), (.38, 7200)], .4), (0, 0), (.2, 1), (.4, 0))), (.08, env(ring(((3080, .5), (4620, .3), (6150, .15)), .4, 6), (0, 0), (.08, .55), (.4, 0)))), .4, .18)
def scrape():
    x = t(.38)
    return room(np.tanh(2 * band(noise(.38), 400, 2600) * (.5 + .5 * np.sign(np.sin(TAU * 44 * x)))) * np.exp(-x * 5), .3, .12)
def lid(): return room(mix(.6, (0, env(sweep(.2, [(0, 1200), (.2, 3200)], .5), (0, 0), (.1, .45), (.2, 0))), (.2, boom(120, .16, 26, 160)), (.2, crack(.03, 1200, 7000, 90, .8)), (.27, ping(1240, .2, 20) * .3)), .3, .16)
def hammer():
    def knock(v): return add(boom(150, .12, 34, 120, v), crack(.05, 900, 7000, 70, .9 * v), ring(((1850, .25), (2960, .16)), .2, 26) * v)
    return room(warm(mix(1.05, (0, knock(.9)), (.2, knock(1)), (.38, knock(.95)), (.54, knock(1)), (.68, knock(1.15))), 1.6), .4, .18)
def craft(): return room(mix(.8, (0, crack(.04, 900, 6000, 80, .7)), (0, boom(170, .1, 40, 90) * .7), (.11, crack(.04, 1100, 7000, 80, .8)), (.11, boom(190, .1, 40, 90) * .7), (.25, ping(1047, .4, 9) * .55), (.32, ping(1397, .42, 8) * .5)), .45, .22)


# ------------------------------------------------------------------ signs
def go(): return room(mix(.75, (0, boom(110, .16, 22, 80) * .7), (0, pluck(523, .4, 7) * .7), (.1, pluck(659, .4, 7) * .7), (.2, pluck(1047, .55, 5) * .8), (.2, ping(2093, .3, 12) * .2)), .5, .24)
def good(): return room(mix(1.25, *[(s, add(pluck(f, .9, 4), .5 * bell(f, .8, 5)) * v) for s, f, v in ((0, 523, .6), (.08, 659, .6), (.16, 784, .65), (.27, 1047, .8))]), .9, .28)
def got(): return room(mix(.9, (0, env(sweep(.3, [(0, 900), (.28, 4200)], .5), (0, 0), (.2, .3), (.3, 0))), (.06, ping(880, .5, 7) * .6), (.16, ping(1319, .6, 6) * .6), (.16, ping(1760, .5, 8) * .25)), .8, .3)
def alert():
    def hit(f): x = t(.15); return np.tanh(2.4 * (np.sin(TAU * f * x) + .4 * np.sin(TAU * f * 2.01 * x))) * np.exp(-x * 14)
    return room(mix(.5, (0, hit(740)), (.13, hit(740)), (.26, hit(988))), .25, .12)
def ready(): return room(mix(.5, (0, ping(988, .24, 13) * .8), (.09, ping(1319, .36, 10))), .5, .24)


# name: function, loudness, how far others hear it. An ability is heard 25 tiles away (FX.HEAR)
SOUNDS = {
    'Use': (use, .42, 25), 'Ult': (ult, .78, 30), 'Got': (got, .45, 3),
    'Power': (power, .7, 28), 'Whoosh': (whoosh, .6, 25), 'Shock': (shock, .72, 28), 'Slam': (slam, .85, 30), 'Guard': (guard, .6, 26), 'Herd': (herd, .75, 28),
    'Flash': (flash, .65, 28), 'Smoke': (smoke, .6, 25), 'Anthem': (anthem, .7, 28), 'Feast': (feast, .55, 25), 'Calm': (calm, .55, 25), 'Craft': (craft, .5, 25), 'Hammer': (hammer, .65, 26),
    'Whistle': (whistle, .55, 28), 'Horn': (horn, .7, 30), 'Radio': (radio, .5, 25), 'Heart': (heart, .85, 12), 'Draw': (draw, .55, 25), 'Breath': (breath, .5, 14),
    'Hone': (hone, .45, 10), 'Scrape': (scrape, .45, 10), 'Lid': (lid, .6, 20), 'Bell': (temple, .6, 28), 'Quiet': (quiet, .5, 12), 'Drum': (drum, .75, 28),
    'Go': (go, .5, 25), 'Good': (good, .5, 25), 'Lull': (lull, .55, 25), 'Ready': (ready, .4, 3), 'Alert': (alert, .5, 3),
}

if __name__ == '__main__':
    out = os.path.join(MEDIA, 'sound')
    os.makedirs(out, exist_ok=True)
    txt = ['/* made by tools/sounds_rnr.py */', 'module Base', '{']
    size = 0
    for name, (fn, vol, far) in SOUNDS.items():
        x = np.asarray(fn(), float)
        x = band(x, 28, 15500, 6)
        # the silent end is cut off
        loud = np.nonzero(np.abs(x) > np.abs(x).max() * .004)[0]
        x = fade(norm(x[:min(len(x), loud[-1] + int(SR * .03))]), .001, .03) * vol
        f = os.path.join(out, 'RNR_%s.wav' % name)
        with wave.open(f, 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((x * 32767).astype('<i2').tobytes())
        size += os.path.getsize(f)
        txt += ['    sound RNR_' + name, '    {', '        category = %s,' % ('UI' if name in ('Ready', 'Alert', 'Got') else 'Player'), '        clip', '        {', '            file = media/sound/RNR_%s.wav,' % name, '            distanceMax = %d,' % far, '        }', '    }', '']
    open(os.path.join(MEDIA, 'scripts', 'RNR_sounds.txt'), 'w', newline='\n').write('\n'.join(txt[:-1] + ['}', '']))
    print('%d sounds, %d KB' % (len(SOUNDS), size // 1024))
