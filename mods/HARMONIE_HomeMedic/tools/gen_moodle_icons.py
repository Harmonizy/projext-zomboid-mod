"""How to Survive moodle icons (HTS 1.2.9), our own drawings.
HM_BloodLoss: red drop. HM_Saline: pale blue drop with a red core.
HM_Stump: a bandaged arm stump. HM_Decline: a cracked heart + down arrow.
HM_FungalImmune (HTS 1.3.4): a green shield over a pair of lungs.
Writes 42/media/ui/<name>.png (30x30) and 42/media/ui/Moodles/128/<name>.png.
Run with /usr/bin/python3 (Pillow) from mods/HARMONIE_HomeMedic."""
from PIL import Image, ImageDraw
import math, os

def drop(S, d, outer, inner, core=None):
    cx, r, cy, tip = S / 2, S * 0.30, S * 0.62, S * 0.10
    ang = math.asin(r / (cy - tip))
    left = (cx - r * math.cos(ang), cy - r * math.sin(ang))
    right = (cx + r * math.cos(ang), cy - r * math.sin(ang))
    d.polygon([(cx, tip), left, right], fill=outer)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=outer)
    r2 = r * 0.82
    d.ellipse([cx - r2, cy - r2 + S * 0.01, cx + r2, cy + r2 + S * 0.01], fill=inner)
    if core:
        r3 = r * 0.38
        d.ellipse([cx - r3, cy - r3 + S * 0.05, cx + r3, cy + r3 + S * 0.05], fill=core)
    d.ellipse([cx - r * 0.55, cy - r * 0.55, cx - r * 0.15, cy - r * 0.05], fill=(255, 255, 255, 170))

def blood(S, d): drop(S, d, (150, 10, 18, 255), (205, 28, 36, 255))
def saline(S, d): drop(S, d, (40, 110, 170, 255), (140, 200, 240, 255), (200, 40, 50, 255))

def stump(S, d):
    # forearm going down-left to a rounded, bandaged end
    skin, edge, band, line = (226, 180, 140, 255), (120, 80, 55, 255), (245, 245, 238, 255), (190, 60, 60, 255)
    w = S * 0.30
    x0, y0, x1, y1 = S * 0.30, S * 0.12, S * 0.70, S * 0.62
    d.rounded_rectangle([x0 - S*0.02, y0 - S*0.02, x1 + S*0.02, y1], radius=S*0.06, fill=edge)
    d.rounded_rectangle([x0, y0, x1, y1], radius=S*0.05, fill=skin)
    d.ellipse([x0 - S*0.02, y1 - S*0.18, x1 + S*0.02, S*0.90], fill=edge)
    d.ellipse([x0, y1 - S*0.16, x1, S*0.88], fill=band)
    d.rectangle([x0, y1 - S*0.20, x1, y1 + S*0.06], fill=band)
    for k in (0.0, 0.08, 0.16):
        yy = y1 - S*0.17 + S*k
        d.line([x0 + S*0.02, yy, x1 - S*0.02, yy + S*0.04], fill=(205, 205, 195, 255), width=max(1, int(S*0.02)))
    d.ellipse([S*0.45, S*0.70, S*0.58, S*0.80], fill=line)

def decline(S, d):
    # a dark red heart with a crack and a down arrow
    import math as m
    pts = []
    for i in range(0, 360, 2):
        t = m.radians(i)
        x = 16 * m.sin(t) ** 3
        y = 13 * m.cos(t) - 5 * m.cos(2 * t) - 2 * m.cos(3 * t) - m.cos(4 * t)
        pts.append((S / 2 + x * S / 40, S * 0.45 - y * S / 40))
    d.polygon(pts, fill=(120, 20, 30, 255))
    inner = [((x - S / 2) * 0.85 + S / 2, (y - S * 0.45) * 0.85 + S * 0.45) for x, y in pts]
    d.polygon(inner, fill=(190, 45, 55, 255))
    w = max(2, int(S * 0.04))
    d.line([S*0.50, S*0.22, S*0.44, S*0.38, S*0.55, S*0.50, S*0.47, S*0.66], fill=(60, 10, 15, 255), width=w)
    # arrow
    ax = S * 0.80
    d.rectangle([ax - S*0.04, S*0.52, ax + S*0.04, S*0.80], fill=(255, 210, 90, 255))
    d.polygon([(ax - S*0.11, S*0.78), (ax + S*0.11, S*0.78), (ax, S*0.95)], fill=(255, 210, 90, 255))

def fungal(S, d):
    # green shield with two pale lungs (immune to cadaveric aspergillosis)
    sh = [(S*0.5, S*0.06), (S*0.88, S*0.18), (S*0.82, S*0.62), (S*0.5, S*0.94), (S*0.18, S*0.62), (S*0.12, S*0.18)]
    d.polygon(sh, fill=(30, 110, 60, 255))
    inner = [((x - S/2)*0.84 + S/2, (y - S/2)*0.84 + S/2) for x, y in sh]
    d.polygon(inner, fill=(70, 175, 95, 255))
    lung = (235, 240, 225, 255)
    d.ellipse([S*0.27, S*0.30, S*0.47, S*0.72], fill=lung)
    d.ellipse([S*0.53, S*0.30, S*0.73, S*0.72], fill=lung)
    w = max(2, int(S*0.05))
    d.line([S*0.5, S*0.18, S*0.5, S*0.42], fill=lung, width=w)
    d.line([S*0.5, S*0.40, S*0.42, S*0.48], fill=lung, width=w)
    d.line([S*0.5, S*0.40, S*0.58, S*0.48], fill=lung, width=w)

def postop(S, d):
    # Surgery 2.0 phase 7: a stitched wound (red line + white stitches) and a small clock
    d.rounded_rectangle([S*0.10, S*0.30, S*0.72, S*0.70], radius=S*0.10, fill=(235, 200, 170, 255))
    w = max(2, int(S*0.05))
    d.line([S*0.18, S*0.50, S*0.64, S*0.50], fill=(170, 30, 40, 255), width=w)
    for i in range(5):
        x = S*(0.22 + i*0.10)
        d.line([x, S*0.42, x, S*0.58], fill=(250, 250, 250, 255), width=max(1, int(S*0.03)))
    d.ellipse([S*0.58, S*0.52, S*0.94, S*0.88], fill=(60, 120, 190, 255))
    d.ellipse([S*0.62, S*0.56, S*0.90, S*0.84], fill=(225, 238, 250, 255))
    d.line([S*0.76, S*0.70, S*0.76, S*0.60], fill=(40, 60, 90, 255), width=w)
    d.line([S*0.76, S*0.70, S*0.84, S*0.70], fill=(40, 60, 90, 255), width=w)

def tissue(S, d):
    # HTS 1.3.19: a tissue box with a white tissue sticking out + a blue tick
    d.rounded_rectangle([S*0.14, S*0.42, S*0.86, S*0.86], radius=S*0.06, fill=(90, 150, 210, 255))
    d.rounded_rectangle([S*0.20, S*0.48, S*0.80, S*0.80], radius=S*0.04, fill=(130, 185, 235, 255))
    d.ellipse([S*0.36, S*0.40, S*0.64, S*0.50], fill=(40, 80, 130, 255))
    d.polygon([(S*0.40, S*0.46), (S*0.30, S*0.14), (S*0.50, S*0.24), (S*0.70, S*0.12), (S*0.60, S*0.46)], fill=(250, 250, 250, 255))
    w = max(2, int(S*0.06))
    d.line([S*0.34, S*0.64, S*0.46, S*0.74, S*0.68, S*0.56], fill=(250, 250, 250, 255), width=w)

def illness(S, d):
    # HTS 1.3.19: a thermometer in a green-grey drop of sweat with a red bulb
    d.ellipse([S*0.10, S*0.10, S*0.90, S*0.90], fill=(120, 150, 110, 255))
    d.ellipse([S*0.16, S*0.16, S*0.84, S*0.84], fill=(170, 200, 150, 255))
    d.rounded_rectangle([S*0.44, S*0.20, S*0.56, S*0.66], radius=S*0.06, fill=(245, 245, 245, 255))
    d.rounded_rectangle([S*0.47, S*0.36, S*0.53, S*0.66], radius=S*0.03, fill=(200, 40, 40, 255))
    d.ellipse([S*0.38, S*0.60, S*0.62, S*0.84], fill=(200, 40, 40, 255))

def make(fn, size):
    S = size * 4
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    fn(S, ImageDraw.Draw(im))
    return im.resize((size, size), Image.LANCZOS)

base = os.path.join("42", "media", "ui")
os.makedirs(os.path.join(base, "Moodles", "128"), exist_ok=True)
for name, fn in (("HM_BloodLoss", blood), ("HM_Saline", saline), ("HM_Stump", stump), ("HM_Decline", decline), ("HM_FungalImmune", fungal), ("HM_PostOp", postop), ("HM_Tissue", tissue), ("HM_IllnessFx", illness)):
    make(fn, 30).save(os.path.join(base, name + ".png"))
    make(fn, 128).save(os.path.join(base, "Moodles", "128", name + ".png"))
print("written")
