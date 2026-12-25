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
for name, f in (("HTSL_Respiratory", lungs), ("HTSL_Course_antibiotic", pill), ("HTSL_Course_garlic", garlic)):
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0)); im = f(ImageDraw.Draw(im)) or im
    os.makedirs(os.path.join(UI, "Moodles", "128"), exist_ok=True)
    im.resize((30, 30), Image.LANCZOS).save(os.path.join(UI, name + ".png"))
    im.resize((128, 128), Image.LANCZOS).save(os.path.join(UI, "Moodles", "128", name + ".png"))
