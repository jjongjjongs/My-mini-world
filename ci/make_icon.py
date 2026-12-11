"""Draws the app icon: the knight's portrait in a gold ring over blue rays.

    python3 ci/make_icon.py        (needs Pillow; run from the project root)

Writes art/icon_background.png and art/icon_foreground.png (Android's two
adaptive layers, 432 px, the ring inside the middle 288 px every launcher
shows) and art/icon.png (both together, 192 px).
"""
import math
from PIL import Image, ImageChops, ImageDraw

S = 432
C = S / 2


def rays() -> Image.Image:
    img = Image.new("RGBA", (S, S), (40, 110, 220, 255))
    d = ImageDraw.Draw(img)
    for k in range(16):
        a0 = 2 * math.pi * k / 16
        a1 = a0 + math.pi / 16
        d.polygon([(C, C), (C + 900 * math.cos(a0), C + 900 * math.sin(a0)),
                   (C + 900 * math.cos(a1), C + 900 * math.sin(a1))], fill=(70, 140, 240, 255))
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    for r in range(170, 0, -4):
        t = 1 - r / 170
        g.ellipse((C - r, C - r, C + r, C + r), fill=(200, 235, 255, int(10 + 120 * t * t)))
    img.alpha_composite(glow)
    shade = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(shade)
    for r in range(0, 320, 4):
        d.ellipse((C - 320 + r, C - 320 + r, C + 320 - r, C + 320 - r), fill=int(110 * (1 - r / 320) ** 2))
    img.paste(Image.new("RGBA", (S, S), (10, 10, 40, 255)), (0, 0), shade)
    return img


def badge() -> Image.Image:
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((76, 76, 356, 356), fill=(70, 40, 10, 255))
    d.ellipse((84, 84, 348, 348), fill=(255, 196, 50, 255))
    d.ellipse((98, 98, 334, 334), fill=(250, 240, 220, 255))
    face = Image.open("art/sprites/dot/portrait.png").convert("RGBA")
    face = face.resize((face.width * 4, face.height * 4), Image.NEAREST)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    layer.alpha_composite(face, (int(C - face.width / 2), int(224 - face.height / 2)))
    inside = Image.new("L", (S, S), 0)
    ImageDraw.Draw(inside).ellipse((98, 98, 334, 334), fill=255)
    layer.putalpha(ImageChops.multiply(layer.split()[3], inside))
    img.alpha_composite(layer)
    return img


bg = rays()
fg = badge()
bg.save("art/icon_background.png")
fg.save("art/icon_foreground.png")
full = bg.copy()
full.alpha_composite(fg)
full.resize((192, 192), Image.LANCZOS).save("art/icon.png")
