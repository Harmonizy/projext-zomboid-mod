# GTP 1.6.0: the dish-buff moodle icon (a bowl with steam), 30 px and 128 px.
# Run: /usr/bin/python3 tools/gen_dishbuff_icon.py  (from mods/HARMONIE_GardenToPlate)
from PIL import Image, ImageDraw
def draw(size):
    S = 4
    W = size * S
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    u = W / 128.0
    # steam
    for i, x in enumerate((44, 64, 84)):
        pts = []
        for k in range(12):
            t = k / 11.0
            y = 58 - t * 40
            xx = x + (8 if (k + i) % 4 < 2 else -8) * (0.4 + 0.6 * t)
            pts.append((xx * u, y * u))
        d.line(pts, fill=(235, 240, 235, 210), width=int(6 * u))
    # bowl
    d.chord([14 * u, 40 * u, 114 * u, 116 * u], 0, 180, fill=(196, 92, 46, 255), outline=(70, 30, 12, 255), width=int(5 * u))
    d.rectangle([12 * u, 74 * u, 116 * u, 82 * u], fill=(230, 150, 70, 255), outline=(70, 30, 12, 255), width=int(4 * u))
    # food surface
    d.ellipse([20 * u, 68 * u, 108 * u, 86 * u], fill=(250, 205, 90, 255))
    d.ellipse([38 * u, 70 * u, 52 * u, 78 * u], fill=(110, 170, 70, 255))
    d.ellipse([70 * u, 72 * u, 86 * u, 80 * u], fill=(200, 60, 50, 255))
    return im.resize((size, size), Image.LANCZOS)
draw(30).save("42/media/ui/DishBuff.png")
draw(128).save("42/media/ui/Moodles/128/DishBuff.png")
print("written")

# GTP 1.10.3: "hunger and thirst held" moodle icon -- a water drop and a
# drumstick with a green tick
def draw_held(size):
    S = 4
    W = size * S
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    u = W / 128.0
    # drumstick (left)
    d.ellipse([10 * u, 30 * u, 62 * u, 82 * u], fill=(170, 95, 40, 255), outline=(80, 40, 15, 255), width=int(4 * u))
    d.line([(52 * u, 72 * u), (72 * u, 98 * u)], fill=(240, 235, 220, 255), width=int(10 * u))
    d.ellipse([66 * u, 92 * u, 82 * u, 108 * u], fill=(240, 235, 220, 255))
    # water drop (right)
    d.polygon([(92 * u, 14 * u), (72 * u, 50 * u), (112 * u, 50 * u)], fill=(70, 160, 230, 255))
    d.ellipse([72 * u, 34 * u, 112 * u, 74 * u], fill=(70, 160, 230, 255))
    d.ellipse([80 * u, 42 * u, 92 * u, 54 * u], fill=(210, 235, 255, 220))
    # green tick (bottom right)
    d.line([(78 * u, 100 * u), (92 * u, 114 * u), (120 * u, 82 * u)], fill=(60, 200, 90, 255), width=int(10 * u))
    return im.resize((size, size), Image.LANCZOS)
draw_held(30).save("42/media/ui/GTPNeedsHeld.png")
draw_held(128).save("42/media/ui/Moodles/128/GTPNeedsHeld.png")
print("written held")

# GTP 1.12.0: vitamin rest-day buff moodle icon -- a capsule with a green star
def draw_vitrest(size):
    S = 4
    W = size * S
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    u = W / 128.0
    # capsule (tilted look: two halves)
    d.rounded_rectangle([14 * u, 44 * u, 98 * u, 84 * u], radius=int(20 * u), fill=(250, 200, 60, 255), outline=(110, 70, 10, 255), width=int(4 * u))
    d.rounded_rectangle([56 * u, 44 * u, 98 * u, 84 * u], radius=int(20 * u), fill=(240, 120, 60, 255), outline=(110, 70, 10, 255), width=int(4 * u))
    d.rectangle([56 * u, 46 * u, 66 * u, 82 * u], fill=(240, 120, 60, 255))
    d.ellipse([24 * u, 52 * u, 40 * u, 60 * u], fill=(255, 245, 210, 220))
    # green star (top right)
    import math
    cx, cy, R, r = 100 * u, 30 * u, 24 * u, 10 * u
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        rr = R if k % 2 == 0 else r
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=(70, 210, 100, 255), outline=(20, 90, 40, 255))
    return im.resize((size, size), Image.LANCZOS)
draw_vitrest(30).save("42/media/ui/GTPVitRest.png")
draw_vitrest(128).save("42/media/ui/Moodles/128/GTPVitRest.png")
print("written vitrest")
