# HARMONIE - ROCK N ROLE: our own short sounds of the abilities.
#   python3 tools/sounds_rnr.py          (needs numpy)
# writes 42/media/sound/RNR_<name>.wav (22 kHz, mono, 16 bit) and the script
# 42/media/scripts/RNR_sounds.txt. Everything is computed here: no recording,
# no sample of anybody. A new one: add a function to the list at the end.
import os
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, '..', '42', 'media')
SR = 22050
rng = np.random.default_rng(17)


def t(sec): return np.arange(int(SR * sec)) / SR
def fade(x, a=.005, r=.05):
    n, m = max(1, int(SR * a)), max(1, int(SR * r))
    x = x.copy(); x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m); return x
def noise(sec): return rng.uniform(-1, 1, int(SR * sec))
def band(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(q, 1)) ** 6) / (1 + (q / hi) ** 6)
    return np.fft.irfft(f, len(x))
def tone(f, sec, parts=((1, 1),)):
    f = np.broadcast_to(f, (int(SR * sec),)); ph = 2 * np.pi * np.cumsum(f) / SR
    return sum(a * np.sin(ph * k) for k, a in parts)
def mix(sec, *at):
    out = np.zeros(int(SR * sec))
    for s, x in at:
        i = int(SR * s); x = x[:len(out) - i]; out[i:i + len(x)] += x
    return out
def bell(f, sec, k=3.):
    x = t(sec)
    return fade(sum(a * np.sin(2 * np.pi * f * m * x) * np.exp(-x * k * d) for m, a, d in ((1, 1, 1), (2.0, .55, 1.5), (2.99, .35, 2.2), (4.2, .22, 3.2), (5.4, .12, 4.5))), .002, .05)


def whistle():
    x = t(.55)
    trill = 2350 + 130 * np.sign(np.sin(2 * np.pi * 34 * x))
    return fade(tone(trill, .55) * (.75 + .25 * np.sin(2 * np.pi * 34 * x)) + band(noise(.55), 1800, 4000) * .25, .01, .06)
def horn():
    f = 146 + 4 * np.sin(2 * np.pi * 5 * t(1.1)); f = f * np.minimum(1, .9 + t(1.1) * 1.2)
    x = tone(f, 1.1, tuple((k, 1 / k ** .8) for k in range(1, 12)))
    return fade(band(np.tanh(x * .8), 90, 1500), .06, .3)
def radio():
    return mix(.4, (0, fade(band(noise(.05), 800, 5000), .001, .02)), (.05, fade(band(noise(.24), 900, 3000) * .35, .005, .03)), (.3, fade(tone(1150, .08), .002, .02) * .6))
def heart():
    def thump(v): x = t(.2); return v * np.sin(2 * np.pi * (48 + 40 * np.exp(-x * 30)) * x) * np.exp(-x * 17) + v * .18 * np.sin(2 * np.pi * 150 * x) * np.exp(-x * 45)
    return fade(mix(1.5, (0, thump(1)), (.19, thump(.7)), (.75, thump(1)), (.94, thump(.7))))
def draw():
    x = t(.7)
    ring = sum(a * np.sin(2 * np.pi * f * x) for f, a in ((2630, .5), (3910, .35), (5270, .25), (6840, .15))) * np.exp(-x * 7)
    slide = band(noise(.7), 2500, 8500) * np.where(x < .22, (x / .22) ** 2, np.exp(-(x - .22) * 16))
    return fade(slide * .9 + ring * np.where(x < .2, .1, .5), .01, .1)
def breath():
    x = t(1.3)
    return fade(band(noise(1.3), 350, 1700) * (np.exp(-((x - .35) / .17) ** 2) + .8 * np.exp(-((x - .95) / .2) ** 2)), .02, .1)
def hone():
    x = t(.42)
    return fade(band(noise(.42), 2200, 7500) * np.sin(np.pi * x / .42) ** 1.4 + .3 * np.sin(2 * np.pi * (3100 + 900 * x) * x) * np.exp(-x * 5) * (x / .42), .01, .06)
def scrape():
    x = t(.35)
    return fade(np.tanh(2 * band(noise(.35), 500, 2200) * (.5 + .5 * np.sign(np.sin(2 * np.pi * 46 * x)))) * np.exp(-x * 5), .005, .06)
def lid():
    pop = tone(np.linspace(210, 90, int(SR * .09)), .09)
    return mix(.5, (0, fade(band(noise(.16), 900, 4000) * .4, .01, .03)), (.2, fade(pop, .001, .05)), (.21, fade(band(noise(.03), 1500, 6000), .001, .01) * .7))
def temple(): return bell(392, 2.4, 1.5)
def quiet():
    x = t(.8)
    return fade(band(noise(.8), 180, 900) * np.sin(np.pi * x / .8) ** 2 + .15 * tone(np.linspace(420, 160, len(x)), .8) * np.sin(np.pi * x / .8) ** 2, .02, .1)
def drum():
    def hit(f, v): x = t(.35); return v * np.sin(2 * np.pi * (f + f * np.exp(-x * 35)) * x) * np.exp(-x * 11) + v * .25 * band(noise(.35), 700, 5000) * np.exp(-x * 40)
    return fade(mix(1.1, (0, hit(80, 1)), (.2, hit(80, .7)), (.4, hit(110, .9)), (.52, hit(110, .8)), (.66, hit(80, 1.1))))
def go(): return mix(.6, (0, bell(523, .3, 9)), (.11, bell(659, .3, 9)), (.22, bell(1047, .38, 7)))
def good(): return mix(1.0, (0, bell(523, .6, 6)), (.09, bell(659, .6, 6)), (.18, bell(784, .6, 6)), (.3, bell(1047, .7, 5)))
def lull(): return mix(2.0, *[(i * .24, bell(f, .8, 4.5) * .8) for i, f in enumerate((784, 659, 523, 587, 523))])
def alert():
    def hit(f): x = t(.16); return np.tanh(2.2 * np.sin(2 * np.pi * f * x) * np.exp(-x * 13)) + .3 * np.sin(2 * np.pi * f * 2 * x) * np.exp(-x * 20)
    return fade(mix(.5, (0, hit(740)), (.13, hit(740)), (.26, hit(990))), .002, .05)
def ready(): return mix(.42, (0, bell(988, .2, 14)), (.09, bell(1319, .32, 11)))


# name: function, loudness, how far others hear it, kind
SOUNDS = {
    'Whistle': (whistle, .6, 20), 'Horn': (horn, .8, 20), 'Radio': (radio, .5, 8), 'Heart': (heart, .9, 3), 'Draw': (draw, .55, 8), 'Breath': (breath, .55, 4),
    'Hone': (hone, .5, 6), 'Scrape': (scrape, .5, 6), 'Lid': (lid, .7, 6), 'Bell': (temple, .6, 14), 'Quiet': (quiet, .5, 3), 'Drum': (drum, .8, 16),
    'Go': (go, .5, 8), 'Good': (good, .5, 8), 'Lull': (lull, .5, 10), 'Ready': (ready, .4, 3), 'Alert': (alert, .5, 3),
}

if __name__ == '__main__':
    out = os.path.join(MEDIA, 'sound')
    os.makedirs(out, exist_ok=True)
    txt = ['/* made by tools/sounds_rnr.py */', 'module Base', '{']
    size = 0
    for name, (fn, vol, far) in SOUNDS.items():
        x = np.asarray(fn(), float)
        x = x / max(1e-9, np.abs(x).max()) * vol
        f = os.path.join(out, 'RNR_%s.wav' % name)
        with wave.open(f, 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((x * 32767).astype('<i2').tobytes())
        size += os.path.getsize(f)
        txt += ['    sound RNR_' + name, '    {', '        category = %s,' % ('UI' if name in ('Ready', 'Alert') else 'Player'), '        clip', '        {', '            file = media/sound/RNR_%s.wav,' % name, '            distanceMax = %d,' % far, '        }', '    }', '']
    open(os.path.join(MEDIA, 'scripts', 'RNR_sounds.txt'), 'w', newline='\n').write('\n'.join(txt[:-1] + ['}', '']))
    print('%d sounds, %d KB' % (len(SOUNDS), size // 1024))
