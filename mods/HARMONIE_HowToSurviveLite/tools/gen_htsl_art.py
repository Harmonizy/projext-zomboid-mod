"""How to Survive LITE moodle pictures (our own drawings, Pillow).
Writes 42/media/ui/<name>.png (30) and 42/media/ui/Moodles/128/<name>.png."""
import os
from PIL import Image, ImageDraw
UI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "42", "media", "ui")
N = 512
def P(*v): return [x * N / 100 for x in v]
def lungs(d):
    dark, pink = (110, 30, 45, 255), (228, 120, 130, 255)
    for grow, c in ((4, dark), (0, pink)):
        for m in (0, 1):
            f = (lambda x: 100 - x) if m else (lambda x: x)
            pts = [(44, 34), (36, 24), (24, 34), (14, 58), (14, 82), (28, 84), (44, 74)]
            cx, cy = 30, 58
            q = [(f(x + (grow if x > cx else -grow)), y + (grow if y > cy else -grow)) for x, y in pts]
            d.polygon([a * N / 100 for p in q for a in p], fill=c)
            d.line([a * N / 100 for p in q + [q[0]] for a in p], fill=c, width=int(N * .06), joint="curve")
    d.line(P(50, 10, 50, 40), fill=dark, width=int(N * .13)); d.line(P(50, 12, 50, 38), fill=(240, 205, 200, 255), width=int(N * .06))
    for a in ((50, 38, 36, 50), (50, 38, 64, 50)): d.line(P(*a), fill=dark, width=int(N * .05))
    for x, y in ((26, 68), (33, 60), (72, 70), (66, 60)): d.ellipse(P(x - 4, y - 4, x + 4, y + 4), fill=(120, 190, 70, 255))
def pill(d):
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0)); e = ImageDraw.Draw(im)
    e.rounded_rectangle(P(8, 32, 92, 68), radius=N * .18, fill=(40, 55, 80, 255))
    e.rounded_rectangle(P(12, 36, 88, 64), radius=N * .14, fill=(245, 245, 240, 255))
    e.rounded_rectangle(P(12, 36, 52, 64), radius=N * .14, fill=(215, 60, 60, 255)); e.rectangle(P(40, 36, 52, 64), fill=(215, 60, 60, 255))
    e.line(P(24, 42, 76, 42), fill=(255, 255, 255, 150), width=int(N * .04))
    return im.rotate(40, Image.BICUBIC)
def garlic(d):
    edge, skin, shade = (95, 70, 95, 255), (246, 240, 232, 255), (205, 180, 205, 255)
    d.line(P(50, 6, 50, 34), fill=edge, width=int(N * .16)); d.ellipse(P(12, 28, 88, 94), fill=edge)
    d.line(P(50, 9, 50, 40), fill=skin, width=int(N * .09)); d.ellipse(P(16, 32, 84, 90), fill=skin)
    d.arc(P(32, 24, 60, 98), 110, 250, fill=shade, width=int(N * .035)); d.arc(P(40, 24, 68, 98), -70, 70, fill=shade, width=int(N * .035))
INK = (45, 38, 48, 255)
def blob(d, pts, fill, w=5, edge=INK):
    q = [v * N / 100 for p in pts for v in p]
    d.polygon(q, fill=fill); d.line(q + q[:4], fill=edge, width=int(N * w / 100), joint="curve")
def oval(d, a, b, c, e, fill, w=5, edge=INK): d.ellipse(P(a, b, c, e), fill=fill, outline=edge, width=int(N * w / 100))
def ln(d, pts, fill=INK, w=5): d.line([v * N / 100 for p in pts for v in p], fill=fill, width=int(N * w / 100), joint="curve")
SKIN, BONE, RED, GREEN = (236, 184, 150, 255), (244, 240, 226, 255), (214, 52, 56, 255), (124, 196, 72, 255)
def wound(d):
    d.rounded_rectangle(P(8, 28, 92, 74), radius=N * .16, fill=SKIN, outline=INK, width=int(N * .05))
    oval(d, 24, 36, 76, 66, (240, 120, 110, 255), 0)
    ln(d, [(28, 56), (42, 46), (56, 54), (72, 44)], (150, 20, 30, 255), 8)
    for x, y in ((34, 46), (50, 56), (64, 44)): ln(d, [(x - 3, y - 8), (x + 5, y + 10)], INK, 3)
    for x, y in ((30, 38), (68, 62)): oval(d, x - 4, y - 4, x + 4, y + 4, GREEN, 0)
def gut(d):
    blob(d, [(40, 8), (54, 8), (54, 28), (74, 26), (88, 44), (84, 70), (62, 88), (36, 84), (22, 70), (14, 80), (8, 70), (22, 56), (36, 58), (44, 44)], (238, 150, 140, 255))
    ln(d, [(44, 66), (54, 58), (62, 68), (74, 56)], (170, 50, 60, 255), 6)
    for x, y in ((60, 40), (74, 44)): oval(d, x - 5, y - 5, x + 5, y + 5, GREEN, 2)
def toxin(d):
    oval(d, 14, 8, 86, 72, BONE); d.rounded_rectangle(P(32, 58, 68, 92), radius=N * .06, fill=BONE, outline=INK, width=int(N * .05))
    d.rectangle(P(36, 54, 64, 70), fill=BONE)
    for x in (24, 54): oval(d, x, 32, x + 22, 54, (70, 160, 60, 255), 4)
    blob(d, [(50, 56), (45, 66), (55, 66)], INK, 1)
    for x in (42, 50, 58): ln(d, [(x, 76), (x, 90)], INK, 3)
def corpse(d):
    blob(d, [(30, 94), (30, 60), (22, 44), (28, 40), (36, 52), (34, 22), (41, 20), (45, 46), (47, 14), (54, 14), (55, 46), (62, 20), (69, 22), (64, 52), (76, 44), (80, 50), (68, 70), (66, 94)], (136, 160, 122, 255), 4)
    for x in (10, 84): ln(d, [(x, 46), (x + 6, 36), (x, 26), (x + 6, 16)], GREEN, 5)
def worm(d):
    p = [(16, 78), (16, 56), (34, 50), (40, 66), (54, 76), (66, 62), (56, 46), (60, 28), (78, 22)]
    for c, w in ((INK, 22), ((240, 168, 176, 255), 14)):
        ln(d, p, c, w); r = w / 2
        for x, y in p: d.ellipse(P(x - r, y - r, x + r, y + r), fill=c)
    for x in (74, 81): oval(d, x - 2, 18, x + 2, 22, INK, 0)
def mite(d):
    for y in (36, 50, 64):
        ln(d, [(50, y), (18, y - 12), (10, y)], INK, 5); ln(d, [(50, y), (82, y - 12), (90, y)], INK, 5)
    oval(d, 26, 22, 74, 86, (206, 120, 74, 255)); oval(d, 38, 10, 62, 32, (170, 86, 56, 255))
    for x, y in ((40, 46), (60, 46), (50, 62), (40, 74), (60, 74)): oval(d, x - 4, y - 4, x + 4, y + 4, (120, 54, 40, 255), 0)
def tetanus(d):
    blob(d, [(44, 6), (92, 12), (86, 26), (72, 26), (26, 92), (14, 96), (18, 82), (54, 22), (42, 18)], (176, 110, 66, 255))
    for x, y in ((58, 38), (46, 54), (34, 74), (70, 18)): oval(d, x - 3, y - 3, x + 4, y + 4, (120, 62, 34, 255), 0)
    ln(d, [(70, 50), (62, 66), (78, 66), (68, 88)], (255, 214, 60, 255), 7)
def head(d, fill=SKIN):
    blob(d, [(30, 94), (30, 76), (18, 60), (18, 34), (34, 14), (60, 12), (78, 28), (80, 46), (90, 60), (80, 64), (78, 80), (60, 82), (60, 94)], fill)
def star(d, x, y, r, c=(255, 214, 60, 255)):
    import math
    blob(d, [(x + (r if k % 2 == 0 else r * .45) * math.sin(k * math.pi / 5), y - (r if k % 2 == 0 else r * .45) * math.cos(k * math.pi / 5)) for k in range(10)], c, 2.5)
def concussion(d):
    head(d); ln(d, [(38, 14), (46, 28), (38, 38), (50, 50)], RED, 6)
    star(d, 16, 16, 13); star(d, 84, 16, 13); star(d, 50, 9, 9)
def delirium(d):
    head(d, (150, 130, 196, 255))
    import math
    ln(d, [(48 + (a / 22) * math.cos(math.radians(a)), 44 + (a / 22) * math.sin(math.radians(a))) for a in range(0, 520, 12)], (250, 240, 255, 255), 5)
def insomnia(d):
    oval(d, 8, 6, 60, 58, (250, 222, 110, 255)); oval(d, 24, 0, 68, 44, (0, 0, 0, 0), 5)
    blob(d, [(8, 72), (30, 54), (70, 54), (92, 72), (70, 90), (30, 90)], BONE)
    oval(d, 36, 57, 64, 87, (90, 140, 200, 255), 4); oval(d, 44, 65, 56, 79, INK, 0)
    for a in ((16, 72, 32, 66), (18, 78, 32, 78), (84, 72, 68, 66), (82, 78, 68, 78)): ln(d, [(a[0], a[1]), (a[2], a[3])], RED, 2.5)
def bottle(d, cap=(240, 240, 236, 255), body=(236, 130, 40, 255), label=None):
    d.rounded_rectangle(P(22, 26, 78, 94), radius=N * .1, fill=body, outline=INK, width=int(N * .05))
    d.rounded_rectangle(P(18, 6, 82, 30), radius=N * .05, fill=cap, outline=INK, width=int(N * .05))
    d.rectangle(P(25, 44, 75, 80), fill=BONE)
    if label: label(d)
def painkiller(d):
    def skull(d):
        oval(d, 36, 46, 64, 70, INK, 0); d.rectangle(P(43, 64, 57, 77), fill=INK)
        for x in (42, 52): oval(d, x, 54, x + 7, 62, BONE, 0)
    bottle(d, label=skull)
def antidep(d):
    def smile(d):
        oval(d, 34, 45, 66, 79, (255, 214, 60, 255), 3); d.arc(P(41, 52, 59, 73), 20, 160, fill=INK, width=int(N * .035))
        for x in (44, 53): oval(d, x, 55, x + 4, 60, INK, 0)
    bottle(d, body=(120, 190, 90, 255), label=smile)
def sleeping(d):
    def z(d): ln(d, [(38, 50), (62, 50), (38, 74), (62, 74)], (60, 80, 160, 255), 6)
    bottle(d, body=(90, 110, 200, 255), label=z)
def beta(d):
    def heart(d): d.polygon(P(50, 78, 32, 60, 34, 50, 44, 48, 50, 54, 56, 48, 66, 50, 68, 60), fill=RED)
    bottle(d, body=(80, 180, 190, 255), label=heart)
def radiation(d):
    oval(d, 6, 6, 94, 94, (255, 214, 40, 255))
    for a in (30, 150, 270): d.pieslice(P(15, 15, 85, 85), a - 60 + 30, a + 30, fill=INK)
    oval(d, 37, 37, 63, 63, (255, 214, 40, 255), 0); oval(d, 42, 42, 58, 58, INK, 0)
# small signs in the lower right corner tell the relatives apart
def over(base, sign):
    def f(d):
        base(d); sign(d)
    return f
def drop(d, c=RED, x=74, y=70, r=17):
    blob(d, [(x, y - r * 1.5), (x + r * .75, y - r * .2), (x + r * .8, y + r * .5), (x, y + r), (x - r * .8, y + r * .5), (x - r * .75, y - r * .2)], c, 4)
def mould(d):
    for x, y, r in ((30, 60, 9), (24, 76, 7), (40, 74, 6), (68, 58, 8), (76, 74, 10), (62, 74, 5)):
        oval(d, x - r, y - r, x + r, y + r, (96, 130, 70, 255), 3); oval(d, x - r / 3, y - r / 3, x + r / 3, y + r / 3, (200, 220, 150, 255), 0)
def fever(d):
    d.rounded_rectangle(P(70, 34, 84, 78), radius=N * .07, fill=BONE, outline=INK, width=int(N * .035)); oval(d, 65, 68, 89, 92, RED, 3.5); d.rectangle(P(74, 48, 80, 76), fill=RED)
def nose(d):
    head(d); oval(d, 80, 48, 96, 64, RED, 4); drop(d, (120, 190, 240, 255), 88, 82, 11)
    ln(d, [(56, 40), (68, 40)], INK, 5)
def can(d):
    d.rectangle(P(20, 22, 80, 86), fill=(170, 176, 184, 255), outline=INK, width=int(N * .05)); oval(d, 20, 76, 80, 96, (170, 176, 184, 255)); d.rectangle(P(23, 70, 77, 86), fill=(170, 176, 184, 255))
    d.rectangle(P(23, 40, 77, 70), fill=(196, 90, 60, 255)); oval(d, 20, 12, 80, 34, (126, 160, 70, 255))
    for x, y in ((38, 20), (56, 24), (64, 18)): oval(d, x - 4, y - 3, x + 4, y + 4, (70, 110, 40, 255), 0)
    for x in (34, 50, 66): ln(d, [(x, 46), (x - 4, 53), (x + 4, 58), (x, 65)], GREEN, 4)
def flake(d):
    import math
    for c, w in ((INK, 15), ((150, 220, 250, 255), 8)):
        for a in (0, 60, 120):
            x, y = 40 * math.sin(math.radians(a)), 40 * math.cos(math.radians(a)); ln(d, [(50 - x, 50 - y), (50 + x, 50 + y)], c, w)
        for a in range(0, 360, 60):
            p = lambda r, t: (50 + r * math.sin(math.radians(a + t)), 50 - r * math.cos(math.radians(a + t)))
            ln(d, [p(36, 22), p(24, 0), p(36, -22)], c, w - 2)
def sun(d):
    star(d, 50, 50, 46, (255, 120, 30, 255)); oval(d, 24, 24, 76, 76, (255, 214, 60, 255))
    for x in (38, 54): ln(d, [(x, 42), (x + 8, 50)], INK, 4); ln(d, [(x + 8, 42), (x, 50)], INK, 4)
    d.arc(P(38, 56, 62, 76), 190, 350, fill=INK, width=int(N * .04))
def leg(d):
    blob(d, [(30, 6), (66, 6), (64, 60), (88, 78), (88, 92), (34, 92), (34, 60)], SKIN)
    oval(d, 36, 22, 62, 60, (230, 80, 80, 255), 0); oval(d, 43, 32, 56, 50, (170, 20, 40, 255), 0)
def blood(d):
    drop(d, RED, 50, 60, 34)
    for x, y in ((42, 60), (58, 66), (50, 78), (52, 46)): oval(d, x - 5, y - 5, x + 5, y + 5, GREEN, 2.5)
ILLS = (("CommonCold", nose), ("Pneumonia", over(lungs, fever)), ("Tuberculosis", over(lungs, drop)), ("Aspergillosis", over(lungs, mould)), ("CorpseSickness", corpse),
        ("FoodPoisoning", can), ("Gastroenteritis", gut), ("Dysentery", over(gut, drop)), ("ToxinPoisoning", toxin), ("Trichinosis", worm), ("Hypothermia", flake),
        ("HeatStroke", sun), ("WoundInfection", wound), ("Cellulitis", leg), ("Sepsis", blood), ("Tetanus", tetanus), ("Scabies", mite), ("Concussion", concussion),
        ("Delirium", delirium), ("Insomnia", insomnia), ("DrugAddiction", painkiller), ("Radiation", radiation))
def clock(d):
    oval(d, 8, 8, 92, 92, BONE, 7); ln(d, [(50, 24), (50, 52), (68, 62)], INK, 8)
def plus(d):
    d.rounded_rectangle(P(10, 10, 90, 90), radius=N * .16, fill=BONE, outline=INK, width=int(N * .06))
    d.rectangle(P(41, 24, 59, 76), fill=(60, 160, 80, 255)); d.rectangle(P(24, 41, 76, 59), fill=(60, 160, 80, 255))
def guide(d):
    d.rounded_rectangle(P(4, 4, 96, 96), radius=N * .2, fill=(38, 96, 74, 255), outline=INK, width=int(N * .05))
    d.rounded_rectangle(P(24, 16, 76, 88), radius=N * .05, fill=BONE, outline=INK, width=int(N * .04))
    d.rounded_rectangle(P(38, 10, 62, 24), radius=N * .04, fill=(150, 158, 170, 255), outline=INK, width=int(N * .03))
    d.rectangle(P(45, 30, 55, 58), fill=RED); d.rectangle(P(36, 39, 64, 49), fill=RED)
    for y in (67, 77): ln(d, [(34, y), (66, y)], (110, 118, 130, 255), 4)
LIST = [("HTSL_Guide", guide)] + [("HTSL_" + n, f) for n, f in ILLS]
LIST += [(f"HTSL_Cool{k}", clock) for k in range(1, 15)] + [(f"HTSL_Ease{k}", plus) for k in range(1, 13)]
for name, f in LIST:
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0)); im = f(ImageDraw.Draw(im)) or im
    os.makedirs(os.path.join(UI, "Moodles", "128"), exist_ok=True)
    im.resize((30, 30), Image.LANCZOS).save(os.path.join(UI, name + ".png"))
    im.resize((128, 128), Image.LANCZOS).save(os.path.join(UI, "Moodles", "128", name + ".png"))
